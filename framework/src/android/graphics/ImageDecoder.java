package android.graphics;

import android.content.res.AssetFileDescriptor;
import android.content.res.AssetManager;
import android.content.res.Resources;
import android.graphics.drawable.BitmapDrawable;
import android.graphics.drawable.Drawable;
import android.util.Size;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.ByteBuffer;
import java.util.concurrent.Callable;

/** 画像を読む（中身は BitmapFactory。絵はページの Safari が読む） */
public final class ImageDecoder implements AutoCloseable {
    public static final int ALLOCATOR_DEFAULT = 0, ALLOCATOR_SOFTWARE = 1, ALLOCATOR_SHARED_MEMORY = 2, ALLOCATOR_HARDWARE = 3;
    public static final int MEMORY_POLICY_LOW_RAM = 0, MEMORY_POLICY_DEFAULT = 1;

    public static abstract class Source {
        abstract byte[] bytes() throws IOException;
        Bitmap resBitmap() { return null; }
    }
    public static class DecodeException extends IOException {
        public static final int SOURCE_EXCEPTION = 1, SOURCE_INCOMPLETE = 2, SOURCE_MALFORMED_DATA = 3;
        private final int error;
        public DecodeException(int error, String msg, Throwable cause) { super(msg, cause); this.error = error; }
        public int getError() { return error; }
    }
    public static class ImageInfo {
        private final Size size; private final String mime;
        ImageInfo(Size s, String m) { size = s; mime = m; }
        public Size getSize() { return size; }
        public String getMimeType() { return mime; }
        public boolean isAnimated() { return false; }
        public ColorSpace getColorSpace() { return null; }
    }
    public interface OnHeaderDecodedListener { void onHeaderDecoded(ImageDecoder decoder, ImageInfo info, Source source); }
    public interface OnPartialImageListener { boolean onPartialImage(DecodeException e); }

    private int tw, th, allocator, policy;
    private boolean unpremul, mutable;
    private Rect crop;
    private PostProcessor post;
    private OnPartialImageListener partial;

    private static byte[] readAll(InputStream in) throws IOException {
        try {
            ByteArrayOutputStream o = new ByteArrayOutputStream();
            byte[] b = new byte[65536];
            int n;
            while ((n = in.read(b)) > 0) o.write(b, 0, n);
            return o.toByteArray();
        } finally { in.close(); }
    }

    public static Source createSource(final File f) {
        return new Source() { byte[] bytes() throws IOException { return readAll(new FileInputStream(f)); } };
    }
    public static Source createSource(final ByteBuffer buf) {
        return new Source() { byte[] bytes() {
            ByteBuffer b = buf.duplicate(); byte[] out = new byte[b.remaining()]; b.get(out); return out; } };
    }
    public static Source createSource(final byte[] data) { return createSource(data, 0, data.length); }
    public static Source createSource(final byte[] data, final int off, final int len) {
        return new Source() { byte[] bytes() { byte[] o = new byte[len]; System.arraycopy(data, off, o, 0, len); return o; } };
    }
    public static Source createSource(final Resources res, final int id) {
        return new Source() {
            byte[] bytes() throws IOException { throw new IOException("resource"); }
            Bitmap resBitmap() { return BitmapFactory.decodeResource(res, id); }
        };
    }
    public static Source createSource(final AssetManager am, final String path) {
        return new Source() { byte[] bytes() throws IOException { return readAll(am.open(path)); } };
    }
    public static Source createSource(final Callable<AssetFileDescriptor> c) {
        return new Source() { byte[] bytes() throws IOException {
            try { return readAll(c.call().createInputStream()); }
            catch (IOException e) { throw e; } catch (Exception e) { throw new IOException(e); } } };
    }
    public static Source createSource(final android.content.ContentResolver cr, final android.net.Uri uri) {
        return new Source() { byte[] bytes() throws IOException { return readAll(cr.openInputStream(uri)); } };
    }

    public static Bitmap decodeBitmap(Source src) throws IOException { return decodeBitmap(src, null); }
    public static Bitmap decodeBitmap(Source src, OnHeaderDecodedListener l) throws IOException {
        ImageDecoder d = new ImageDecoder();
        Bitmap rb = src.resBitmap();
        if (rb != null) {
            if (l != null) l.onHeaderDecoded(d, new ImageInfo(new Size(rb.getWidth(), rb.getHeight()), "image/png"), src);
            return d.scale(rb);
        }
        byte[] b = src.bytes();
        BitmapFactory.Options o = new BitmapFactory.Options();
        o.inJustDecodeBounds = true;
        BitmapFactory.decodeByteArray(b, 0, b.length, o);
        if (o.outWidth <= 0) throw new DecodeException(DecodeException.SOURCE_MALFORMED_DATA, "画像の形が分かりません", null);
        if (l != null) l.onHeaderDecoded(d, new ImageInfo(new Size(o.outWidth, o.outHeight), o.outMimeType), src);
        Bitmap bm = BitmapFactory.decodeByteArray(b, 0, b.length);
        if (bm == null) throw new DecodeException(DecodeException.SOURCE_MALFORMED_DATA, "画像を読めません", null);
        return d.scale(bm);
    }
    public static Drawable decodeDrawable(Source src) throws IOException { return decodeDrawable(src, null); }
    public static Drawable decodeDrawable(Source src, OnHeaderDecodedListener l) throws IOException {
        return new BitmapDrawable(null, decodeBitmap(src, l));
    }
    public static boolean isMimeTypeSupported(String mime) {
        return mime != null && (mime.equals("image/png") || mime.equals("image/jpeg") || mime.equals("image/webp") || mime.equals("image/gif") || mime.equals("image/bmp"));
    }

    private Bitmap scale(Bitmap bm) {
        if (tw > 0 && th > 0 && (tw != bm.getWidth() || th != bm.getHeight())) return Bitmap.createScaledBitmap(bm, tw, th, true);
        return bm;
    }

    public void setTargetSize(int w, int h) { tw = w; th = h; }
    public void setTargetSampleSize(int s) { }
    public void setAllocator(int a) { allocator = a; }
    public int getAllocator() { return allocator; }
    public void setMemorySizePolicy(int p) { policy = p; }
    public int getMemorySizePolicy() { return policy; }
    public void setUnpremultipliedRequired(boolean b) { unpremul = b; }
    public boolean isUnpremultipliedRequired() { return unpremul; }
    public void setMutableRequired(boolean b) { mutable = b; }
    public boolean isMutableRequired() { return mutable; }
    public void setTargetColorSpace(ColorSpace cs) { }
    public void setCrop(Rect r) { crop = r; }
    public Rect getCrop() { return crop; }
    public void setPostProcessor(PostProcessor p) { post = p; }
    public PostProcessor getPostProcessor() { return post; }
    public void setOnPartialImageListener(OnPartialImageListener l) { partial = l; }
    public OnPartialImageListener getOnPartialImageListener() { return partial; }
    public void setDecodeAsAlphaMask(boolean b) { }
    public void close() { }
}
