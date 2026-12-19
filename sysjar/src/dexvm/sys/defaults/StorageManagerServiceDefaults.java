package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（StorageManagerService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class StorageManagerServiceDefaults extends android.os.storage.IStorageManager.Stub {
    protected StorageManagerServiceDefaults() { super(); }
    protected StorageManagerServiceDefaults(android.os.PermissionEnforcer c0) { super(c0); }
    @Override public void abortChanges(java.lang.String p0, boolean p1) { throw DefHit.denyMsg("StorageManagerService.abortChanges", "no permission to commit checkpoint changes"); }
    @Override public void abortIdleMaintenance() { throw DefHit.deny("StorageManagerService.abortIdleMaintenance", "android.permission.MOUNT_FORMAT_FILESYSTEMS"); }
    @Override public void benchmark(java.lang.String p0, android.os.IVoldTaskListener p1) { throw DefHit.deny("StorageManagerService.benchmark", "android.permission.MOUNT_FORMAT_FILESYSTEMS"); }
    @Override public void commitChanges() { throw DefHit.denyMsg("StorageManagerService.commitChanges", "no permission to commit checkpoint changes"); }
    @Override public void disableAppDataIsolation(java.lang.String p0, int p1, int p2) { throw DefHit.denyMsg("StorageManagerService.disableAppDataIsolation", "no permission to enable app visibility"); }
    @Override public void fixupAppDir(java.lang.String p0) { /* 本物と同じ答え */ }
    @Override public void forgetAllVolumes() { throw DefHit.deny("StorageManagerService.forgetAllVolumes", "android.permission.MOUNT_UNMOUNT_FILESYSTEMS"); }
    @Override public void forgetVolume(java.lang.String p0) { throw DefHit.deny("StorageManagerService.forgetVolume", "android.permission.MOUNT_UNMOUNT_FILESYSTEMS"); }
    @Override public void format(java.lang.String p0) { throw DefHit.deny("StorageManagerService.format", "android.permission.MOUNT_FORMAT_FILESYSTEMS"); }
    @Override public void fstrim(int p0, android.os.IVoldTaskListener p1) { throw DefHit.deny("StorageManagerService.fstrim", "android.permission.MOUNT_FORMAT_FILESYSTEMS"); }
    @Override public void lockCeStorage(int p0) { throw DefHit.deny("StorageManagerService.lockCeStorage", "android.permission.STORAGE_INTERNAL"); }
    @Override public void mount(java.lang.String p0) { throw DefHit.deny("StorageManagerService.mount", "android.permission.MOUNT_UNMOUNT_FILESYSTEMS"); }
    @Override public void notifyAppIoBlocked(java.lang.String p0, int p1, int p2, int p3) { throw DefHit.deny("StorageManagerService.notifyAppIoBlocked", "android.permission.WRITE_MEDIA_STORAGE"); }
    @Override public void notifyAppIoResumed(java.lang.String p0, int p1, int p2, int p3) { throw DefHit.deny("StorageManagerService.notifyAppIoResumed", "android.permission.WRITE_MEDIA_STORAGE"); }
    @Override public void partitionMixed(java.lang.String p0, int p1) { throw DefHit.deny("StorageManagerService.partitionMixed", "android.permission.MOUNT_FORMAT_FILESYSTEMS"); }
    @Override public void partitionPrivate(java.lang.String p0) { throw DefHit.deny("StorageManagerService.partitionPrivate", "android.permission.MOUNT_FORMAT_FILESYSTEMS"); }
    @Override public void partitionPublic(java.lang.String p0) { throw DefHit.deny("StorageManagerService.partitionPublic", "android.permission.MOUNT_FORMAT_FILESYSTEMS"); }
    @Override public void runIdleMaintenance() { throw DefHit.deny("StorageManagerService.runIdleMaintenance", "android.permission.MOUNT_FORMAT_FILESYSTEMS"); }
    @Override public void runMaintenance() { throw DefHit.deny("StorageManagerService.runMaintenance", "android.permission.MOUNT_UNMOUNT_FILESYSTEMS"); }
    @Override public void setCloudMediaProvider(java.lang.String p0) { throw DefHit.deny("StorageManagerService.setCloudMediaProvider", "android.permission.WRITE_MEDIA_STORAGE"); }
    @Override public void setDebugFlags(int p0, int p1) { throw DefHit.deny("StorageManagerService.setDebugFlags", "android.permission.MOUNT_UNMOUNT_FILESYSTEMS"); }
    @Override public void setPrimaryStorageUuid(java.lang.String p0, android.content.pm.IPackageMoveObserver p1) { throw DefHit.deny("StorageManagerService.setPrimaryStorageUuid", "android.permission.MOUNT_UNMOUNT_FILESYSTEMS"); }
    @Override public void setVolumeNickname(java.lang.String p0, java.lang.String p1) { throw DefHit.deny("StorageManagerService.setVolumeNickname", "android.permission.MOUNT_UNMOUNT_FILESYSTEMS"); }
    @Override public void setVolumeUserFlags(java.lang.String p0, int p1, int p2) { throw DefHit.deny("StorageManagerService.setVolumeUserFlags", "android.permission.MOUNT_UNMOUNT_FILESYSTEMS"); }
    @Override public void shutdown(android.os.storage.IStorageShutdownObserver p0) { throw DefHit.deny("StorageManagerService.shutdown", "android.permission.SHUTDOWN"); }
    @Override public void startCheckpoint(int p0) { throw DefHit.denyMsg("StorageManagerService.startCheckpoint", "no permission to start filesystem checkpoint"); }
    @Override public void unmount(java.lang.String p0) { throw DefHit.deny("StorageManagerService.unmount", "android.permission.MOUNT_UNMOUNT_FILESYSTEMS"); }
}
