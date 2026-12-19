package android.os;

/** DexVM 版。いつも「空きは十分」（ファイルはメモリの中） */
public class StatFs {
    private static final long BLOCK = 4096, COUNT = 16L * 1024 * 1024 * 1024 / BLOCK, FREE = 8L * 1024 * 1024 * 1024 / BLOCK;
    public StatFs(String path) {}
    public void restat(String path) {}
    public int getBlockSize() { return (int) BLOCK; }
    public long getBlockSizeLong() { return BLOCK; }
    public int getBlockCount() { return (int) COUNT; }
    public long getBlockCountLong() { return COUNT; }
    public int getFreeBlocks() { return (int) FREE; }
    public long getFreeBlocksLong() { return FREE; }
    public int getAvailableBlocks() { return (int) FREE; }
    public long getAvailableBlocksLong() { return FREE; }
    public long getFreeBytes() { return FREE * BLOCK; }
    public long getAvailableBytes() { return FREE * BLOCK; }
    public long getTotalBytes() { return COUNT * BLOCK; }
}
