package java.util.concurrent;

import java.util.Collection;

/** DexVM 版（スレッド 1 本用） */
public class LinkedTransferQueue<E> extends dexvm.LoopQueue<E> implements TransferQueue<E> {
    public LinkedTransferQueue() {}
    public LinkedTransferQueue(Collection<? extends E> c) { addAll(c); }
    public boolean tryTransfer(E e) { return false; }
    public void transfer(E e) { put(e); }
    public boolean tryTransfer(E e, long t, TimeUnit u) { return false; }
    public boolean hasWaitingConsumer() { return false; }
    public int getWaitingConsumerCount() { return 0; }
}
