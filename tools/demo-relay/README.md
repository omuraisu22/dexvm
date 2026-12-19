# DexVM ブラウザ版デモのネットの中継

日本語 | [English](#english)

ブラウザのページは TCP や TLS を自分で開けません。`dexvm_relay.py` を手元で動かすと、デモのアプリの通信（DNS・TCP・TLS）をこれが代わりにします。iPad アプリの `DexVMNet.swift` と同じ頼み（dns・open・tls・write・read・avail・close）を WebSocket で受けます。

```sh
python3 dexvm_relay.py              # ws://127.0.0.1:8099 で待つ
python3 dexvm_relay.py --port 9000  # 別の番号で
```

デモの最初の画面の「4. インターネット（中継）」に `ws://127.0.0.1:8099` を入れてから、アプリを動かします。試し用の `net.apk` で、https のページを読めるか確かめられます。

- 要るもの: Python 3.11 以上（標準のものだけ。ほかに入れる物はありません）。Android なら Termux の `pkg install python` で動きます
- ブラウザと同じ機械で動かしてください。https のページ（GitHub Pages）から `ws://` でつなげるのは、その機械の中（127.0.0.1・localhost）だけです
- この機械の中（127.0.0.1）からだけ受け、決めたページ（`https://omuraisu22.github.io` と、この機械の `http://localhost`・`http://127.0.0.1`）からの接続だけ受けます。ほかのページからは `--origin https://…` で足します
- つなぐ先は公開のインターネットだけです（家の中の機器・この機械自身には `--allow-private` を付けない限りつなぎません）
- https の暗号と証明書の確かめは中継が（Python の `ssl` とこの機械の信頼の設定で）します。中継はアプリの通信の中身を見られるので、自分で動かした物だけを使ってください
- できないこと: アプリが自分で TLS をする時の証明書の確かめ（`verify`）、UDP

## English

Browser pages cannot open TCP or TLS. Run `dexvm_relay.py` on your side and it does the demo apps' networking (DNS, TCP, TLS), accepting the same requests as the iPad app's `DexVMNet.swift` over a WebSocket. Start it with `python3 dexvm_relay.py` (Python 3.11+, standard library only; works in Termux on Android), then enter `ws://127.0.0.1:8099` under "4. Internet (relay)" on the demo's start page. Run it on the same machine as the browser: an https page can only reach `ws://` on 127.0.0.1/localhost. It listens on 127.0.0.1 only, accepts only the allowed page origins (add more with `--origin`), connects only to public internet addresses unless `--allow-private` is given, and does TLS and certificate checks with Python's `ssl` and the machine's trust store. The relay can see the apps' traffic, so only use one you run yourself. Not supported: verifying certificates for apps that do their own TLS, and UDP.
