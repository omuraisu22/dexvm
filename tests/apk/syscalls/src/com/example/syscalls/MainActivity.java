package com.example.syscalls;
import android.app.Activity; import android.os.Bundle; import android.util.Log;
import android.system.*; import android.net.*;
import java.io.*; import java.net.*; import java.nio.ByteBuffer; import java.lang.reflect.*;
import static android.system.OsConstants.*;
public class MainActivity extends Activity {
  static void log(String s) { Log.i("SC", s); }
  interface T { String run() throws Throwable; }
  static void t(String name, T f) {
    long t0 = System.nanoTime();
    try { log(name + ": " + f.run() + " (" + (System.nanoTime() - t0) / 1000000 + " ms)"); }
    catch (ErrnoException e) { log(name + ": ErrnoException " + e.getMessage()); }
    catch (Throwable e) { log(name + ": " + e); }
  }
  static Object hos() throws Exception { return Class.forName("libcore.io.Libcore").getField("os").get(null); }
  static Object hcall(String m, Class<?>[] ps, Object... a) throws Throwable {
    Object os = hos(); Method mm = os.getClass().getMethod(m, ps);
    try { return mm.invoke(os, a); } catch (InvocationTargetException e) { throw e.getCause(); }
  }
  static Object h(String m, Object... a) throws Throwable {
    Object os = hos();
    for (Method mm : os.getClass().getMethods()) if (mm.getName().equals(m) && mm.getParameterTypes().length == a.length) {
      try { return mm.invoke(os, a); } catch (InvocationTargetException e) { throw e.getCause(); }
    }
    throw new NoSuchMethodException(m);
  }
  static Object f(Object o, String n) throws Exception { return o.getClass().getField(n).get(o); }
  static Object mk(String c, Class<?>[] ps, Object... a) throws Exception { return Class.forName(c).getConstructor(ps).newInstance(a); }
  static int k(String n) throws Exception { return OsConstants.class.getField(n).getInt(null); }
  @Override protected void onCreate(Bundle b) {
    super.onCreate(b);
    final File dir = getCacheDir();
    new Thread(() -> {
      t("pipe", () -> {
        FileDescriptor[] p = Os.pipe();
        new Thread(() -> { try { Thread.sleep(200); Os.write(p[1], "hello".getBytes(), 0, 5); Thread.sleep(100); Os.close(p[1]); } catch (Throwable e) { log("pipe w " + e); } }).start();
        byte[] buf = new byte[16]; int n = Os.read(p[0], buf, 0, 16); int m = Os.read(p[0], buf, 5, 11);
        Os.close(p[0]);
        return "read " + n + " '" + new String(buf, 0, n) + "' then " + m;
      });
      t("pipe2 nonblock", () -> {
        FileDescriptor[] p = (FileDescriptor[]) h("pipe2", O_NONBLOCK);
        try { Os.read(p[0], new byte[4], 0, 4); return "no error?"; } catch (ErrnoException e) { return "empty read " + (e.errno == EAGAIN ? "EAGAIN" : "errno " + e.errno); }
        finally { Os.close(p[0]); Os.close(p[1]); }
      });
      t("pipe stream", () -> {
        FileDescriptor[] p = Os.pipe();
        FileOutputStream o = new FileOutputStream(p[1]); FileInputStream i = new FileInputStream(p[0]);
        o.write("abc".getBytes()); int av = i.available(); o.close(); Os.close(p[1]);   // fd から作った流れは fd を閉じない
        byte[] all = new byte[10]; int n = i.read(all); int e = i.read(); i.close(); Os.close(p[0]);
        return "available " + av + ", read " + n + ", then " + e;
      });
      t("readv/writev", () -> {
        FileDescriptor[] p = Os.pipe();
        int w = Os.writev(p[1], new Object[]{"ab".getBytes(), ByteBuffer.wrap("cde".getBytes())}, new int[]{0, 0}, new int[]{2, 3});
        byte[] x = new byte[3], y = new byte[2];
        int r = Os.readv(p[0], new Object[]{x, y}, new int[]{0, 0}, new int[]{3, 2});
        Os.close(p[0]); Os.close(p[1]);
        return "wrote " + w + " read " + r + " " + new String(x) + "|" + new String(y);
      });
      t("poll pipe", () -> {
        FileDescriptor[] p = Os.pipe();
        StructPollfd pf = new StructPollfd(); pf.fd = p[0]; pf.events = (short) POLLIN;
        int a = Os.poll(new StructPollfd[]{pf}, 0);
        new Thread(() -> { try { Thread.sleep(150); Os.write(p[1], new byte[]{1}, 0, 1); } catch (Throwable e) {} }).start();
        int c = Os.poll(new StructPollfd[]{pf}, 2000);
        Os.close(p[0]); Os.close(p[1]);
        return "before " + a + ", after " + c + " revents " + pf.revents;
      });
      t("socketpair", () -> {
        FileDescriptor a = new FileDescriptor(), c = new FileDescriptor();
        Os.socketpair(AF_UNIX, SOCK_STREAM, 0, a, c);
        Os.write(a, "ping".getBytes(), 0, 4); byte[] buf = new byte[8]; int n = Os.read(c, buf, 0, 8);
        Os.write(c, "pong".getBytes(), 0, 4); int m = Os.read(a, buf, 4, 4);
        Os.close(a); int e = Os.read(c, buf, 0, 8); Os.close(c);
        return new String(buf, 0, 8) + " n=" + n + " m=" + m + " after close " + e;
      });
      t("loopback tcp", () -> {
        ServerSocket ss = new ServerSocket(0, 5, InetAddress.getByName("127.0.0.1"));
        int port = ss.getLocalPort();
        new Thread(() -> { try (Socket s = ss.accept()) { byte[] buf = new byte[64]; int n = s.getInputStream().read(buf); s.getOutputStream().write(("echo:" + new String(buf, 0, n)).getBytes()); } catch (Throwable e) { log("srv " + e); } }).start();
        try (Socket s = new Socket("127.0.0.1", port)) {
          s.setSoTimeout(3000);
          s.getOutputStream().write("hi".getBytes());
          byte[] buf = new byte[64]; int n = s.getInputStream().read(buf);
          String r = new String(buf, 0, n) + " port " + port + " peer " + s.getRemoteSocketAddress();
          ss.close(); return r;
        }
      });
      t("loopback no listener", () -> { try (Socket s = new Socket()) { s.connect(new InetSocketAddress("127.0.0.1", 9), 2000); return "connected?"; } });
      t("local socket", () -> {
        LocalServerSocket ls = new LocalServerSocket("dexvm-test");
        new Thread(() -> { try { LocalSocket s = ls.accept(); s.getOutputStream().write("local!".getBytes()); s.close(); } catch (Throwable e) { log("lsrv " + e); } }).start();
        LocalSocket c = new LocalSocket(); c.connect(new LocalSocketAddress("dexvm-test"));
        byte[] buf = new byte[16]; int n = c.getInputStream().read(buf); c.close(); ls.close();
        return new String(buf, 0, n);
      });
      t("mmap file", () -> {
        File f = new File(dir, "mm.bin"); try (FileOutputStream o = new FileOutputStream(f)) { o.write("0123456789".getBytes()); }
        FileDescriptor fd = Os.open(f.getPath(), O_RDWR, 0);
        long addr = Os.mmap(0, 10, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
        Class<?> mem = Class.forName("libcore.io.Memory");
        byte first = (byte) mem.getMethod("peekByte", long.class).invoke(null, addr);
        mem.getMethod("pokeByte", long.class, byte.class).invoke(null, addr + 1, (byte) 'X');
        Os.msync(addr, 10, MS_SYNC); Os.munmap(addr, 10); Os.close(fd);
        byte[] back = new byte[10]; try (FileInputStream i = new FileInputStream(f)) { i.read(back); }
        return "first '" + (char) first + "' file now " + new String(back);
      });
      t("memfd", () -> {
        FileDescriptor fd = Os.memfd_create("buf", 0);
        Os.write(fd, "memfd-data".getBytes(), 0, 10);
        Os.lseek(fd, 0, SEEK_SET); byte[] b2 = new byte[10]; Os.read(fd, b2, 0, 10);
        StructStat st = Os.fstat(fd); Os.close(fd);
        return new String(b2) + " size " + st.st_size;
      });
      t("mmap anon", () -> { long a = Os.mmap(0, 4096, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, null, 0); byte[] v = new byte[1]; Os.mincore(a, 4096, v); Os.mlock(a, 4096); Os.munlock(a, 4096); Os.munmap(a, 4096); return "ok mincore " + v[0]; });
      t("uname", () -> { StructUtsname u = Os.uname(); return u.sysname + " " + u.release + " " + u.machine + " os.version=" + System.getProperty("os.version"); });
      t("ids", () -> "uid " + Os.getuid() + " euid " + Os.geteuid() + " gid " + Os.getgid() + " egid " + Os.getegid() + " pid " + Os.getpid() + " ppid " + Os.getppid() + " pgid " + h("getpgid", 0));
      t("getpwuid", () -> { Object p = h("getpwuid", Os.getuid()); return f(p, "pw_name") + " " + f(p, "pw_uid") + " " + f(p, "pw_dir") + " " + f(p, "pw_shell"); });
      t("getpwnam root", () -> { Object p = h("getpwnam", "root"); return p == null ? "null" : f(p, "pw_name") + " " + f(p, "pw_uid"); });
      t("setuid self", () -> { Os.setuid(Os.getuid()); return "ok"; });
      t("setuid 0", () -> { Os.setuid(0); return "became root?"; });
      t("prctl dumpable", () -> "" + Os.prctl(PR_GET_DUMPABLE, 0, 0, 0, 0));
      t("capget", () -> { Object[] d = (Object[]) h("capget", mk("android.system.StructCapUserHeader", new Class<?>[]{int.class, int.class}, 0x20080522, 0)); return d.length + " eff " + f(d[0], "effective"); });
      t("environ", () -> { String[] e = Os.environ(); for (String s : e) if (s.startsWith("ANDROID_ROOT=")) return e.length + " vars, " + s; return e.length + " vars"; });
      t("strsignal", () -> Os.strsignal(9) + " / " + Os.strsignal(SIGTERM));
      t("inet_pton", () -> Os.inet_pton(AF_INET, "192.168.1.2") + " " + Os.inet_pton(AF_INET6, "fe80::1") + " " + Os.inet_pton(AF_INET, "1.2.3"));
      t("if_nametoindex", () -> "lo=" + Os.if_nametoindex("lo") + " wlan0=" + Os.if_nametoindex("wlan0") + " 1=" + Os.if_indextoname(1));
      t("getrlimit", () -> { Object r = hcall("getrlimit", new Class<?>[]{int.class}, k("RLIMIT_NOFILE")); return "NOFILE " + r.getClass().getField("rlim_cur").get(r) + "/" + r.getClass().getField("rlim_max").get(r); });
      t("getifaddrs", () -> { Object[] r = (Object[]) hcall("getifaddrs", new Class<?>[0]); StringBuilder s = new StringBuilder(r.length + ":"); for (Object o : r) s.append(" ").append(o.getClass().getField("ifa_name").get(o)).append(" ").append(o.getClass().getField("ifa_addr").get(o)); return s.toString(); });
      t("NetworkInterface", () -> { StringBuilder s = new StringBuilder(); for (java.util.Enumeration<NetworkInterface> e = NetworkInterface.getNetworkInterfaces(); e != null && e.hasMoreElements(); ) s.append(e.nextElement().getName()).append(" "); return s.toString(); });
      t("execve", () -> { Os.execve("/system/bin/sh", new String[]{"sh"}, new String[0]); return "ran?"; });
      t("Runtime.exec", () -> { Process p = Runtime.getRuntime().exec(new String[]{"/system/bin/ls"}); return "started? " + p; });
      t("kill other", () -> { Os.kill(1, 0); return "ok?"; });
      t("kill self 0", () -> { Os.kill(Os.getpid(), 0); return "alive"; });
      t("waitpid", () -> { h("waitpid", -1, mk("android.system.Int32Ref", new Class<?>[]{int.class}, 0), 0); return "child?"; });
      t("symlink", () -> { Os.symlink("/x", new File(dir, "ln").getPath()); return "made?"; });
      t("mkfifo", () -> { Os.mkfifo(new File(dir, "fifo").getPath(), 0600); return "made?"; });
      t("tcdrain", () -> { FileDescriptor[] p = Os.pipe(); try { Os.tcdrain(p[1]); return "ok?"; } finally { Os.close(p[0]); Os.close(p[1]); } });
      t("sendfile", () -> {
        File f = new File(dir, "sf.txt"); try (FileOutputStream o = new FileOutputStream(f)) { o.write("sendfile!".getBytes()); }
        FileDescriptor in = Os.open(f.getPath(), O_RDONLY, 0); FileDescriptor[] p = Os.pipe();
        long n = Os.sendfile(p[1], in, null, 100); byte[] buf = new byte[16]; int r = Os.read(p[0], buf, 0, 16);
        Os.close(in); Os.close(p[0]); Os.close(p[1]); return n + " " + new String(buf, 0, r);
      });
      log("SC: done");
    }).start();
  }
}
