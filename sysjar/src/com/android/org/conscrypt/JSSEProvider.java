package com.android.org.conscrypt;

import java.security.Provider;

/** 本物は Conscrypt の「HarmonyJSSE」（KeyStore・TrustManager の古い形）。DexVM ではまだ何も出さない（https は dexvm.net で行う） */
public final class JSSEProvider extends Provider {
    public JSSEProvider() { super("HarmonyJSSE", 1.0, "Harmony JSSE Provider (DexVM)"); }
}
