package android.os.storage;
public class StorageManager {
    public StorageManager() {}
    public java.util.List<StorageVolume> getStorageVolumes() { java.util.ArrayList<StorageVolume> l = new java.util.ArrayList<>(); l.add(new StorageVolume()); return l; }
    public StorageVolume getPrimaryStorageVolume() { return new StorageVolume(); }
    public StorageVolume getStorageVolume(java.io.File f) { return new StorageVolume(); }
    public boolean isAllocationSupported(java.io.FileDescriptor fd) { return false; }
    public long getAllocatableBytes(java.util.UUID u) { return 1L << 32; }
}
