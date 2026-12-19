package dexvm;

import java.util.*;
import java.util.concurrent.*;

/** スレッドが 1 本なので「待つ」ことはできない。空のまま take すると止まる代わりに例外にする */
public class LoopQueue<E> extends AbstractQueue<E> implements BlockingQueue<E>, java.io.Serializable {
    protected final ArrayDeque<E> q = new ArrayDeque<>();
    protected final int cap;
    public LoopQueue() { this(Integer.MAX_VALUE); }
    public LoopQueue(int cap) { this.cap = cap; }
    public Iterator<E> iterator() { return q.iterator(); }
    public int size() { return q.size(); }
    public boolean offer(E e) { if (e == null) throw new NullPointerException(); if (q.size() >= cap) return false; q.add(e); return true; }
    public E poll() { return q.poll(); }
    public E peek() { return q.peek(); }
    public void put(E e) { if (!offer(e)) throw new IllegalStateException("DexVM: キューがいっぱい（待てない）"); }
    public boolean offer(E e, long t, TimeUnit u) { return offer(e); }
    public E take() { E e = q.poll(); if (e == null) throw new IllegalStateException("DexVM: 空のキューを待つことはできない"); return e; }
    public E poll(long t, TimeUnit u) { return q.poll(); }
    public int remainingCapacity() { return cap - q.size(); }
    public int drainTo(Collection<? super E> c) { return drainTo(c, Integer.MAX_VALUE); }
    public int drainTo(Collection<? super E> c, int max) { int n = 0; while (n < max && !q.isEmpty()) { c.add(q.poll()); n++; } return n; }
}
