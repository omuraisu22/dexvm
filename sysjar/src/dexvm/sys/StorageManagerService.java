package dexvm.sys;

import android.os.UserHandle;
import android.os.storage.IStorageManager;
import android.os.storage.StorageVolume;
import java.io.File;

/**
 * 本物の StorageManagerService（"mount"）の代わり。端末の中の共有ストレージ（/storage/emulated/0）が 1 つだけある。
 * 中身は DexVM のファイル（VFS）。
 */
public abstract class StorageManagerService extends StorageManagerServiceDefaults {
    static final String PATH = "/storage/emulated/0";

    private static StorageVolume primary(int userId) {
        File path = new File("/storage/emulated/" + userId);
        path.mkdirs();
        return new StorageVolume("emulated;" + userId, path, new File("/data/media/" + userId),
            "内部共有ストレージ", true, false, true, false, false, 0L, UserHandle.of(userId), null, null, "mounted");
    }

    @Override public StorageVolume[] getVolumeList(int userId, String callingPackage, int flags) {
        return new StorageVolume[]{ primary(userId) };
    }
    /** アプリ用のフォルダ（Android/data/パッケージ/… など）を作る（本物は vold に頼む） */
    @Override public void mkdirs(String callingPkg, String path) {
        new File(path).mkdirs();
    }
    @Override public boolean isCeStorageUnlocked(int userId) { return true; }
    @Override public long getCacheQuotaBytes(String volumeUuid, int uid) { return 256L << 20; }
    @Override public long getCacheSizeBytes(String volumeUuid, int uid) { return 0; }
    @Override public long getAllocatableBytes(String volumeUuid, int flags, String callingPackage) { return 8L << 30; }

    @Override public String getPrimaryStorageUuid() { return android.os.storage.StorageManager.UUID_PRIVATE_INTERNAL; }
    @Override public android.os.storage.DiskInfo[] getDisks() { return new android.os.storage.DiskInfo[0]; }
    @Override public android.os.storage.VolumeInfo[] getVolumes(int flags) { return new android.os.storage.VolumeInfo[0]; }
    @Override public android.os.storage.VolumeRecord[] getVolumeRecords(int flags) { return new android.os.storage.VolumeRecord[0]; }
    @Override public int getExternalStorageMountMode(int uid, String pkg) { return 4; }
    @Override public long getInternalStorageBlockDeviceSize() { return 64L << 30; }
    @Override public int getInternalStorageRemainingLifetime() { return -1; }
    @Override public boolean isObbMounted(String f) { return false; }
    @Override public String getMountedObbPath(String f) { return null; }
    @Override public boolean isAppIoBlocked(String uuid, int uid, int tid, int reason) { return false; }
    @Override public long lastMaintenance() { return 0; }
    @Override public boolean needsCheckpoint() { return false; }
    @Override public boolean supportsCheckpoint() { return false; }
    @Override public String getCloudMediaProvider() { return null; }
    @Override public android.app.PendingIntent getManageSpaceActivityIntent(String pkg, int code) { return null; }
    @Override public com.android.internal.os.AppFuseMount mountProxyFileDescriptorBridge() { return null; }
    @Override public android.os.ParcelFileDescriptor openProxyFileDescriptor(int a, int b, int c) { return null; }

    // --- step53: 差し込める記憶装置（SD カードや USB）は無いので、変化の知らせも来ない
    @Override public void registerListener(android.os.storage.IStorageEventListener l) {}
    @Override public void unregisterListener(android.os.storage.IStorageEventListener l) {}

    // --- step56j: OBB（ゲームの追加データの入れ物）を中身ごとつなぐ仕組み（loop 装置）は iPad に無い。
    // 本物がつなげなかった時と同じく、「つなげなかった」「つないでいない」の知らせを返す（知らせが無いと、アプリはずっと待つ）
    @Override public void mountObb(String rawPath, String canonicalPath, android.os.storage.IObbActionListener l, int nonce, android.content.res.ObbInfo info) {
        DefHit.once("StorageManagerService.mountObb", "OBB はつなげません（iPad にはその仕組みがありません）: " + rawPath);
        if (l != null) try { l.onObbResult(rawPath, nonce, android.os.storage.OnObbStateChangeListener.ERROR_COULD_NOT_MOUNT); } catch (android.os.RemoteException e) { }
    }
    @Override public void unmountObb(String rawPath, boolean force, android.os.storage.IObbActionListener l, int nonce) {
        if (l != null) try { l.onObbResult(rawPath, nonce, android.os.storage.OnObbStateChangeListener.ERROR_NOT_MOUNTED); } catch (android.os.RemoteException e) { }
    }
    // --- step56k: 場所を空ける。本物: 強く空ける印（FLAG_ALLOCATE_AGGRESSIVE）は ALLOCATE_AGGRESSIVE が要る。
    // 空きが足りなければ IOException（ParcelableException に包む）。DexVM には消せるキャッシュの持ち主がほかに無いので、空きをそのまま見る
    @Override public void allocateBytes(String volumeUuid, long bytes, int flags, String callingPackage) {
        if ((flags & android.os.storage.StorageManager.FLAG_ALLOCATE_AGGRESSIVE) != 0 && !DefHit.holds("android.permission.ALLOCATE_AGGRESSIVE"))
            throw DefHit.deny("StorageManagerService.allocateBytes", "android.permission.ALLOCATE_AGGRESSIVE");
        long free = getAllocatableBytes(volumeUuid, flags, callingPackage);
        if (bytes > free) throw new android.os.ParcelableException(new java.io.IOException(
            "Failed to allocate " + bytes + " because only " + free + " allocatable"));
    }
}
