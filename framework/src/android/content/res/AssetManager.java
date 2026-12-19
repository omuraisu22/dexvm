package android.content.res;

import java.io.ByteArrayInputStream;
import java.io.FileNotFoundException;
import java.io.IOException;
import java.io.InputStream;

/** DexVM 版。APK の assets/ の中を読む（書き込みは無い） */
public final class AssetManager implements AutoCloseable {
    public static final int ACCESS_UNKNOWN = 0, ACCESS_RANDOM = 1, ACCESS_STREAMING = 2, ACCESS_BUFFER = 3;
    private static AssetManager shared;
    public static AssetManager get() { if (shared == null) shared = new AssetManager(); return shared; }
    public static AssetManager getSystem() { return get(); }
    public InputStream open(String name) throws IOException { return open(name, ACCESS_STREAMING); }
    public InputStream open(String name, int mode) throws IOException {
        while (name.startsWith("/")) name = name.substring(1);
        byte[] b = dexvm.Host.apkFile("assets/" + name);
        if (b == null) throw new FileNotFoundException(name);
        return new ByteArrayInputStream(b);
    }
    public AssetFileDescriptor openFd(String name) throws IOException { throw new FileNotFoundException("openFd: " + name); }
    public String[] list(String path) throws IOException {
        String[] all = dexvm.Host.apkList("assets/" + (path.isEmpty() ? "" : path + "/"));
        return all == null ? new String[0] : all;
    }
    public String[] getLocales() { return new String[0]; }
    public void close() {}
}
