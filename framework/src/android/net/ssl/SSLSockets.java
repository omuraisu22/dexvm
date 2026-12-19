package android.net.ssl;

import javax.net.ssl.SSLSocket;

/** DexVM 版。DexVM の TLS（dexvm.net.TlsSocket）だけを扱う */
public final class SSLSockets {
    private SSLSockets() {}
    public static boolean isSupportedSocket(SSLSocket socket) { return socket instanceof dexvm.net.TlsSocket; }
    public static void setUseSessionTickets(SSLSocket socket, boolean useSessionTickets) {
        if (!isSupportedSocket(socket)) throw new IllegalArgumentException("not supported: " + socket);
    }
    public static void exportKeyingMaterial(SSLSocket socket, String label, byte[] context, int length) throws javax.net.ssl.SSLException {
        throw new javax.net.ssl.SSLException("exportKeyingMaterial");
    }
}
