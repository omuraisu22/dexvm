package dexvm.sys.jni;

/**
 * Conscrypt の NativeCrypto（本物は BoringSSL の C の関数）の代わり。
 * DexVM の https の暗号は iPad がするので、ここでは「使える暗号の名前の表」のような、
 * クラスの準備（static の初期化）に要るものだけを答える。ほかの関数は 0・null が返る。
 * これが無いと NativeCrypto・Platform の準備が失敗し、証明書を確かめる TrustManagerImpl が作れない。
 */
public final class com_android_org_conscrypt_NativeCrypto {
    private com_android_org_conscrypt_NativeCrypto() {}

    /** BoringSSL の "ALL" と同じ並び: 偶数番目が標準の名前、奇数番目が OpenSSL の名前 */
    private static final String[] CIPHERS = {
        "TLS_ECDHE_ECDSA_WITH_AES_128_GCM_SHA256", "ECDHE-ECDSA-AES128-GCM-SHA256",
        "TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256", "ECDHE-RSA-AES128-GCM-SHA256",
        "TLS_ECDHE_ECDSA_WITH_AES_256_GCM_SHA384", "ECDHE-ECDSA-AES256-GCM-SHA384",
        "TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384", "ECDHE-RSA-AES256-GCM-SHA384",
        "TLS_ECDHE_ECDSA_WITH_CHACHA20_POLY1305_SHA256", "ECDHE-ECDSA-CHACHA20-POLY1305",
        "TLS_ECDHE_RSA_WITH_CHACHA20_POLY1305_SHA256", "ECDHE-RSA-CHACHA20-POLY1305",
        "TLS_ECDHE_PSK_WITH_CHACHA20_POLY1305_SHA256", "ECDHE-PSK-CHACHA20-POLY1305",
        "TLS_ECDHE_ECDSA_WITH_AES_128_CBC_SHA", "ECDHE-ECDSA-AES128-SHA",
        "TLS_ECDHE_RSA_WITH_AES_128_CBC_SHA", "ECDHE-RSA-AES128-SHA",
        "TLS_ECDHE_PSK_WITH_AES_128_CBC_SHA", "ECDHE-PSK-AES128-CBC-SHA",
        "TLS_ECDHE_ECDSA_WITH_AES_256_CBC_SHA", "ECDHE-ECDSA-AES256-SHA",
        "TLS_ECDHE_RSA_WITH_AES_256_CBC_SHA", "ECDHE-RSA-AES256-SHA",
        "TLS_ECDHE_PSK_WITH_AES_256_CBC_SHA", "ECDHE-PSK-AES256-CBC-SHA",
        "TLS_RSA_WITH_AES_128_GCM_SHA256", "AES128-GCM-SHA256",
        "TLS_RSA_WITH_AES_256_GCM_SHA384", "AES256-GCM-SHA384",
        "TLS_RSA_WITH_AES_128_CBC_SHA", "AES128-SHA",
        "TLS_PSK_WITH_AES_128_CBC_SHA", "PSK-AES128-CBC-SHA",
        "TLS_RSA_WITH_AES_256_CBC_SHA", "AES256-SHA",
        "TLS_PSK_WITH_AES_256_CBC_SHA", "PSK-AES256-CBC-SHA",
        "SSL_RSA_WITH_3DES_EDE_CBC_SHA", "DES-CBC3-SHA",
    };

    public static String[] get_cipher_names(String selector) { return CIPHERS.clone(); }

    /** AES を速く計算する仕組みがあるか（iPad にはある。並べる順番を決めるだけ） */
    public static int EVP_has_aes_hardware() { return 1; }
}
