package java.util.concurrent;

/** DexVM 版。スレッドが 1 本なので、ふつうのキューとして動かす */
public class SynchronousQueue<E> extends dexvm.LoopQueue<E> {
    public SynchronousQueue() {}
    public SynchronousQueue(boolean fair) {}
}
