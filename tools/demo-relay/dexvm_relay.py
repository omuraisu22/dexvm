#!/usr/bin/env python3
"""DexVM ブラウザ版デモの「ネットの中継」。

ブラウザのページは TCP や TLS を自分で開けないので、デモのアプリの通信（DNS・TCP・TLS）をこれが代わりにします。
自分のパソコン（または Android の Termux）で動かし、デモの最初の画面で「中継の場所」に ws://127.0.0.1:8099 を入れます。

  python3 dexvm_relay.py            # ws://127.0.0.1:8099 で待つ
  python3 dexvm_relay.py --port 9000

・外の物は何も要りません（Python 3.8 以上の標準だけ）。
・この機械の中（127.0.0.1）からだけ受けます。どのページからでも使えないように、決めたページ（Origin）からの接続だけ受けます
  （既定: https://omuraisu22.github.io と、この機械の http://localhost・http://127.0.0.1）。--origin で足せます。
・つなぐ先は公開のインターネットだけです（家の中の機器・この機械自身・特別なアドレスには、--allow-private を付けない限りつなぎません）。
・https の暗号（TLS）と証明書の確かめは、ここ（Python の ssl とこの機械の信頼の設定）でします。
  アプリから見ると iPad のアプリと同じ形です。中継はアプリの通信の中身を見られるので、自分で動かした物だけを使ってください。

The network relay for DexVM's browser demo. Browsers cannot open raw TCP/TLS, so this small program does DNS, TCP and TLS for the
demo's apps. Run it on your own computer (or in Termux on Android) and enter ws://127.0.0.1:8099 as the relay on the demo's start page.
No third-party packages. Listens on 127.0.0.1 only and accepts only the allowed page origins. Connects only to public internet addresses
unless --allow-private is given. TLS and certificate checks are done here with Python's ssl module and this machine's trust store.
"""
import argparse, asyncio, base64, hashlib, ipaddress, json, os, secrets, socket, ssl, struct, sys, time

MAX_CONNS = 64
MAX_READ = 1 << 20
IDLE_CLOSE = 600


def log(*a):
    print(time.strftime("%H:%M:%S"), *a, flush=True)


class Conn:
    def __init__(self, reader, writer, host):
        self.r, self.w, self.host = reader, writer, host
        self.used = time.monotonic()
        self.chain = b""

    def close(self):
        try:
            self.w.close()
        except Exception:
            pass


def write_chain(ders):
    out = bytearray(b"DXC1")
    for d in ders[:16]:
        out += struct.pack(">I", len(d)) + d
    return bytes(out)


class Relay:
    def __init__(self, allow_private):
        self.allow_private = allow_private
        self.conns = {}
        self.ctx = ssl.create_default_context()

    def public_ok(self, ip):
        if self.allow_private:
            return True
        a = ipaddress.ip_address(ip)
        return a.is_global and not a.is_multicast

    async def resolve(self, host):
        try:
            return [ipaddress.ip_address(host).packed]
        except ValueError:
            pass
        loop = asyncio.get_running_loop()
        infos = await loop.getaddrinfo(host, None, type=socket.SOCK_STREAM)
        out = []
        for fam, _, _, _, sa in infos:
            b = ipaddress.ip_address(sa[0].split("%")[0]).packed
            if b not in out:
                out.append(b)
        return out

    def chain_of(self, writer):
        sobj = writer.get_extra_info("ssl_object")
        if sobj is None:
            return b""
        ders = []
        try:
            ders = [c.public_bytes(ssl._ssl.ENCODING_DER) if hasattr(c, "public_bytes") else bytes(c) for c in sobj.get_verified_chain()]
        except Exception:
            try:
                ders = [sobj.getpeercert(binary_form=True)]
            except Exception:
                ders = []
        return write_chain([d for d in ders if d])

    async def handle(self, op, q, body):
        if op == "dns":
            host = q.get("host", "")
            try:
                ips = await self.resolve(host)
            except Exception:
                ips = []
            if not ips:
                return 404, ("名前が見つかりません: " + host).encode()
            return 200, b"".join(bytes([len(i)]) + i for i in ips)
        if op == "open":
            if len(self.conns) >= MAX_CONNS:
                return 503, ("つなぐ数が多すぎます（同時に %d 本まで）" % MAX_CONNS).encode()
            port = int(q.get("port") or 80)
            tls = q.get("tls") == "1"
            ms = float(q.get("timeout") or 0)
            timeout = max(1, min(ms / 1000, 60)) if ms > 0 else 15
            sni = q.get("sni") or q.get("host")
            if q.get("ip"):
                ips = [bytes.fromhex(q["ip"])]
            else:
                try:
                    ips = await self.resolve(q.get("host", ""))
                except Exception:
                    ips = []
                if not ips:
                    return 404, ("名前が見つかりません: " + q.get("host", "")).encode()
            ok_ips = [i for i in ips if self.public_ok(ipaddress.ip_address(i))]
            if not ok_ips:
                return 502, ("家の中・特別なアドレスにはつなぎません（%s）" % ipaddress.ip_address(ips[0])).encode()
            last, code = "つながりません", 502
            for ip in ok_ips:
                addr = str(ipaddress.ip_address(ip))
                try:
                    r, w = await asyncio.wait_for(asyncio.open_connection(
                        addr, port, ssl=self.ctx if tls else None, server_hostname=(sni or None) if tls else None), timeout)
                except asyncio.TimeoutError:
                    last, code = "時間切れです（%s:%d）" % (addr, port), 408
                    continue
                except ssl.SSLError as e:
                    return 495, ("暗号の始めに失敗しました: %s" % e).encode()
                except OSError as e:
                    last, code = "つながりません（%s:%d）: %s" % (addr, port, e), 502
                    continue
                cid = secrets.randbelow(2 ** 31 - 2) + 1
                while cid in self.conns:
                    cid = secrets.randbelow(2 ** 31 - 2) + 1
                c = Conn(r, w, sni)
                if tls:
                    c.chain = self.chain_of(w)
                self.conns[cid] = c
                log("つないだ", addr, port, "tls" if tls else "", sni or "")
                return 200, str(cid).encode()
            return code, last.encode()
        if op in ("tls", "write", "read", "avail", "close"):
            try:
                cid = int(q.get("id", ""))
            except ValueError:
                cid = -1
            c = self.conns.get(cid)
            if op == "close":
                if c:
                    self.conns.pop(cid, None); c.close()
                return 200, b""
            if op == "avail":
                return 200, str(len(getattr(c.r, "_buffer", b"")) if c else 0).encode()
            if not c:
                return 400, "番号が違います".encode()
            c.used = time.monotonic()
            if op == "tls":
                sni = q.get("sni") or c.host
                try:
                    await asyncio.wait_for(c.w.start_tls(self.ctx, server_hostname=sni or None), 30)
                except AttributeError:
                    return 495, "この Python では、つないだ後で暗号にできません（Python 3.11 以上が要ります）".encode()
                except asyncio.TimeoutError:
                    return 408, "暗号の始めが時間切れです".encode()
                except (ssl.SSLError, ssl.CertificateError) as e:
                    return 495, ("証明書を信頼できません（%s）: %s" % (sni or "名前なし", e)).encode()
                except OSError as e:
                    return 502, str(e).encode()
                c.host = sni
                c.chain = self.chain_of(c.w)
                log("暗号にした", sni or "")
                return 200, c.chain
            if op == "write":
                try:
                    c.w.write(body); await c.w.drain()
                except OSError as e:
                    return 502, str(e).encode()
                return 200, b""
            if op == "read":
                try:
                    want = int(q.get("max") or 65536)
                except ValueError:
                    want = 0
                if want <= 0:
                    return 400, "読む大きさ（max）が正しくありません".encode()
                ms = float(q.get("timeout") or 0)
                t = min(ms / 1000, 60) if ms > 0 else 60
                try:
                    data = await asyncio.wait_for(c.r.read(min(want, MAX_READ)), t)
                except asyncio.TimeoutError:
                    return 408, b""
                except (OSError, ssl.SSLError) as e:
                    return 502, str(e).encode()
                return (200, data) if data else (204, b"")
        if op == "verify":
            return 495, "中継では、アプリが自分でした暗号の証明書は確かめられません".encode()
        if op == "stats":
            return 200, ("中継: 接続 %d 本" % len(self.conns)).encode()
        return 400, ("知らない頼み: " + op).encode()

    async def sweep(self):
        while True:
            await asyncio.sleep(30)
            now = time.monotonic()
            for k, c in list(self.conns.items()):
                if now - c.used > IDLE_CLOSE:
                    self.conns.pop(k, None); c.close()


# ---- 小さな WebSocket サーバー（RFC 6455。テキストと分割は使わない） ----
GUID = b"258EAFA5-E914-47DA-95CA-C5AB0DC85B11"


async def ws_read(reader):
    """1 つのメッセージ（バイナリ）を読む。閉じたら None"""
    buf = bytearray()
    while True:
        h = await reader.readexactly(2)
        fin, opcode = h[0] & 0x80, h[0] & 0x0F
        masked, n = h[1] & 0x80, h[1] & 0x7F
        if n == 126:
            n = struct.unpack(">H", await reader.readexactly(2))[0]
        elif n == 127:
            n = struct.unpack(">Q", await reader.readexactly(8))[0]
        if n > (80 << 20):
            return None
        mask = await reader.readexactly(4) if masked else b"\0\0\0\0"
        data = bytearray(await reader.readexactly(n))
        for i in range(n):
            data[i] ^= mask[i & 3]
        if opcode == 8:
            return None
        if opcode == 9:   # ping → pong はしない（ブラウザは送らない）
            continue
        buf += data
        if fin:
            return bytes(buf)


def ws_frame(data, opcode=2):
    n = len(data)
    if n < 126:
        h = bytes([0x80 | opcode, n])
    elif n < 65536:
        h = bytes([0x80 | opcode, 126]) + struct.pack(">H", n)
    else:
        h = bytes([0x80 | opcode, 127]) + struct.pack(">Q", n)
    return h + data


async def client(reader, writer, relay, origins):
    peer = writer.get_extra_info("peername")
    try:
        head = await asyncio.wait_for(reader.readuntil(b"\r\n\r\n"), 10)
    except Exception:
        writer.close(); return
    lines = head.decode("latin-1").split("\r\n")
    hdr = {}
    for l in lines[1:]:
        if ":" in l:
            k, v = l.split(":", 1); hdr[k.strip().lower()] = v.strip()
    origin = hdr.get("origin", "")
    ok_origin = origin in origins or any(origin.startswith(p) for p in ("http://localhost:", "http://127.0.0.1:")) or origin in ("http://localhost", "http://127.0.0.1")
    key = hdr.get("sec-websocket-key")
    if not key or hdr.get("upgrade", "").lower() != "websocket" or not ok_origin:
        writer.write(b"HTTP/1.1 403 Forbidden\r\nContent-Length: 0\r\nConnection: close\r\n\r\n")
        log("断った（このページからは受けません）:", origin or "Origin なし")
        await writer.drain(); writer.close(); return
    acc = base64.b64encode(hashlib.sha1(key.encode() + GUID).digest()).decode()
    writer.write(("HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: %s\r\n\r\n" % acc).encode())
    await writer.drain()
    log("デモのページがつながった:", origin)
    lock = asyncio.Lock()

    async def one(msg):
        # 頼み: [4 バイトの長さ][JSON {"r": 番号, "op": …, "q": {…}}][送る中身]
        try:
            n = struct.unpack(">I", msg[:4])[0]
            req = json.loads(msg[4:4 + n].decode())
            body = msg[4 + n:]
            op = str(req.get("op", ""))
            code, out = await relay.handle(op, {k: str(v) for k, v in (req.get("q") or {}).items()}, body)
            if code not in (200, 204) and not (op == "read" and code == 408):
                log("失敗", op, code, out[:200].decode("utf-8", "replace"))
        except Exception as e:
            req = req if isinstance(locals().get("req"), dict) else {"r": 0}
            code, out = 500, ("中継の中の失敗: %s" % e).encode()
        meta = json.dumps({"r": req.get("r", 0), "c": code}).encode()
        async with lock:
            writer.write(ws_frame(struct.pack(">I", len(meta)) + meta + out))
            await writer.drain()

    tasks = set()
    try:
        while True:
            msg = await ws_read(reader)
            if msg is None:
                break
            t = asyncio.ensure_future(one(msg)); tasks.add(t); t.add_done_callback(tasks.discard)
    except (asyncio.IncompleteReadError, ConnectionError):
        pass
    finally:
        for t in tasks:
            t.cancel()
        writer.close()
        log("デモのページが離れた")


async def main():
    ap = argparse.ArgumentParser(description="DexVM ブラウザ版デモのネットの中継 / network relay for the DexVM browser demo")
    ap.add_argument("--port", type=int, default=8099)
    ap.add_argument("--origin", action="append", default=[], help="受けるページの Origin を足す（例: https://example.github.io）")
    ap.add_argument("--allow-private", action="store_true", help="家の中の機器・この機械にもつなぐ")
    a = ap.parse_args()
    origins = {"https://omuraisu22.github.io"} | set(a.origin)
    relay = Relay(a.allow_private)
    srv = await asyncio.start_server(lambda r, w: client(r, w, relay, origins), "127.0.0.1", a.port)
    asyncio.ensure_future(relay.sweep())
    log("待っています: ws://127.0.0.1:%d （受けるページ: %s）" % (a.port, ", ".join(sorted(origins)) + "、localhost"))
    async with srv:
        await srv.serve_forever()


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        pass
