package android.net.ssl;

import javax.net.ssl.SSLEngine;

/** DexVM 版（SSLEngine は使わない） */
public final class SSLEngines {
    private SSLEngines() {}
    public static boolean isSupportedEngine(SSLEngine engine) { return false; }
    public static void setUseSessionTickets(SSLEngine engine, boolean use) { throw new IllegalArgumentException("not supported"); }
}
