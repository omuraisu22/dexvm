package android.media;

import java.util.UUID;

/** 暗号つきの動画（DRM）。DexVM には無いので作れない */
public final class MediaCrypto {
    public MediaCrypto(UUID uuid, byte[] initData) throws MediaCryptoException {
        throw new MediaCryptoException("DexVM: DRM is not supported");
    }
    public static boolean isCryptoSchemeSupported(UUID uuid) { return false; }
    public boolean requiresSecureDecoderComponent(String mime) { return false; }
    public void setMediaDrmSession(byte[] sessionId) throws MediaCryptoException {}
    public void release() {}
}
