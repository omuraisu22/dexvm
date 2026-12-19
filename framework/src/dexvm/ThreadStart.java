package dexvm;

/** Thread.start で、あとから「そのスレッドの上」として run を動かす */
public final class ThreadStart implements Runnable {
    private final Thread t;
    public ThreadStart(Thread t) { this.t = t; }
    public void run() { Host.runAs(t, t); }
}
