package dexvm.sys;

import android.app.IApplicationThread;
import android.app.IServiceConnection;
import android.app.ReceiverInfo;
import android.app.ServiceStartArgs;
import android.content.ComponentName;
import android.content.IIntentReceiver;
import android.content.IIntentSender;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.pm.ActivityInfo;
import android.content.pm.PackageParser;
import android.content.pm.ParceledListSlice;
import android.content.pm.ServiceInfo;
import android.content.res.CompatibilityInfo;
import android.os.Binder;
import android.os.Bundle;
import android.os.IBinder;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;

/**
 * 本物の ActiveServices・BroadcastQueue・PendingIntentController の代わり（アプリは 1 つ、プロセスも 1 つ）。
 * Service の作成・開始・結びつけ、放送（BroadcastReceiver）、PendingIntent をアプリの ActivityThread に頼む。
 */
final class Components {
    private Components() {}

    static IApplicationThread app() {
        return ((ActivityManagerService) ServiceManager.INSTANCE.getService("activity")).app;
    }
    private static String me() { return Sys.app("package"); }

    // ---------------- Service ----------------
    static final class Rec {
        ComponentName name;
        ServiceInfo info;
        final IBinder token = new Binder();
        final IBinder bindToken = new Binder();
        boolean created, started, bindRequested;
        int lastStartId;
        IBinder binder;
        Intent bindIntent;
        final ArrayList<IServiceConnection> conns = new ArrayList<>();
    }
    private static final HashMap<ComponentName, Rec> services = new HashMap<>();
    private static long bindSeq;

    /** Intent に合うこのアプリの Service（無ければ null） */
    static ServiceInfo resolveService(Intent intent) {
        ComponentName c = intent.getComponent();
        String pkg = intent.getPackage();
        for (PackageParser.Service s : Apps.pkg().services) {
            boolean match;
            if (c != null) match = me().equals(c.getPackageName()) && s.className.equals(c.getClassName());
            else {
                match = false;
                if (pkg != null && !pkg.equals(me())) return null;
                for (PackageParser.ServiceIntentInfo f : s.intents) {
                    if (f.match(intent.getAction(), intent.getType(), intent.getScheme(), intent.getData(), intent.getCategories(), "dexvm") >= 0) { match = true; break; }
                }
            }
            if (!match) continue;
            ServiceInfo si = PackageParser.generateServiceInfo(s, 0x80, android.content.pm.pkg.FrameworkPackageUserState.DEFAULT, 0);
            if (si != null) si.applicationInfo = Apps.applicationInfo();
            return si;
        }
        return null;
    }

    private static Rec rec(Intent intent, boolean create) {
        ServiceInfo si = resolveService(intent);
        if (si == null) { Sys.log("Service が見つからない: " + intent); return null; }
        ComponentName cn = new ComponentName(si.packageName, si.name);
        Rec r = services.get(cn);
        if (r == null && create) {
            r = new Rec(); r.name = cn; r.info = si; services.put(cn, r);
        }
        return r;
    }
    private static Rec byToken(IBinder token) {
        for (Rec r : services.values()) if (r.token == token) return r;
        return null;
    }
    private static void ensureCreated(Rec r) throws android.os.RemoteException {
        if (r.created) return;
        r.created = true;
        Sys.log("Service を作る: " + r.name.getClassName());
        app().scheduleCreateService(r.token, r.info, CompatibilityInfo.DEFAULT_COMPATIBILITY_INFO, 0);
    }
    private static void maybeStop(Rec r) throws android.os.RemoteException {
        if (r.started || !r.conns.isEmpty()) return;
        if (r.bindRequested) app().scheduleUnbindService(r.token, r.bindToken, r.bindIntent);
        if (r.created) app().scheduleStopService(r.token);
        services.remove(r.name);
    }

    static synchronized ComponentName startService(Intent intent) throws android.os.RemoteException {
        Rec r = rec(intent, true);
        if (r == null) return null;
        ensureCreated(r);
        r.started = true;
        int id = ++r.lastStartId;
        ArrayList<ServiceStartArgs> l = new ArrayList<>();
        l.add(new ServiceStartArgs(false, id, 0, intent));
        app().scheduleServiceArgs(r.token, new ParceledListSlice<>(l));
        return r.name;
    }
    static synchronized int stopService(Intent intent) throws android.os.RemoteException {
        Rec r = rec(intent, false);
        if (r == null) return 0;
        r.started = false;
        maybeStop(r);
        return 1;
    }
    static synchronized boolean stopServiceToken(IBinder token, int startId) throws android.os.RemoteException {
        Rec r = byToken(token);
        if (r == null) return false;
        if (startId >= 0 && startId != r.lastStartId) return false;
        r.started = false;
        maybeStop(r);
        return true;
    }
    static synchronized int bindService(Intent intent, IServiceConnection conn) throws android.os.RemoteException {
        Rec r = rec(intent, true);
        if (r == null) return 0;
        ensureCreated(r);
        if (!r.conns.contains(conn)) r.conns.add(conn);
        if (r.binder != null) {
            conn.connected(r.name, r.binder, null, false);
        } else if (!r.bindRequested) {
            r.bindRequested = true;
            r.bindIntent = new Intent(intent);
            app().scheduleBindService(r.token, r.bindToken, r.bindIntent, false, 0, ++bindSeq);
        }
        return 1;
    }
    static synchronized void publishService(IBinder token, IBinder service) throws android.os.RemoteException {
        Rec r = byToken(token);
        if (r == null) return;
        r.binder = service;
        for (IServiceConnection c : new ArrayList<>(r.conns)) c.connected(r.name, service, null, false);
    }
    static synchronized boolean unbindService(IServiceConnection conn) throws android.os.RemoteException {
        boolean found = false;
        for (Rec r : new ArrayList<>(services.values())) {
            if (r.conns.remove(conn)) { found = true; maybeStop(r); }
        }
        return found;
    }
    static synchronized IBinder peekService(Intent intent) {
        Rec r = rec(intent, false);
        return r == null ? null : r.binder;
    }
    static synchronized List<android.app.ActivityManager.RunningServiceInfo> running() {
        ArrayList<android.app.ActivityManager.RunningServiceInfo> l = new ArrayList<>();
        for (Rec r : services.values()) {
            android.app.ActivityManager.RunningServiceInfo i = new android.app.ActivityManager.RunningServiceInfo();
            i.service = r.name; i.pid = android.os.Process.myPid(); i.uid = android.os.Process.myUid();
            i.process = Apps.applicationInfo().processName; i.started = r.started; i.clientCount = r.conns.size();
            l.add(i);
        }
        return l;
    }

    // ---------------- 放送（BroadcastReceiver） ----------------
    private static final class Reg { IIntentReceiver receiver; IntentFilter filter; }
    private static final ArrayList<Reg> receivers = new ArrayList<>();
    private static final HashMap<String, Intent> sticky = new HashMap<>();
    static {
        // 本物の BatteryService が出し続ける「電池の状態」（registerReceiver(null, …) で読まれる）
        Intent b = new Intent(Intent.ACTION_BATTERY_CHANGED);
        b.putExtra(android.os.BatteryManager.EXTRA_PRESENT, true);
        b.putExtra(android.os.BatteryManager.EXTRA_LEVEL, 100);
        b.putExtra(android.os.BatteryManager.EXTRA_SCALE, 100);
        b.putExtra(android.os.BatteryManager.EXTRA_STATUS, android.os.BatteryManager.BATTERY_STATUS_FULL);
        b.putExtra(android.os.BatteryManager.EXTRA_HEALTH, android.os.BatteryManager.BATTERY_HEALTH_GOOD);
        b.putExtra(android.os.BatteryManager.EXTRA_PLUGGED, android.os.BatteryManager.BATTERY_PLUGGED_AC);
        b.putExtra(android.os.BatteryManager.EXTRA_TEMPERATURE, 250);
        b.putExtra(android.os.BatteryManager.EXTRA_VOLTAGE, 4200);
        b.putExtra(android.os.BatteryManager.EXTRA_TECHNOLOGY, "Li-ion");
        sticky.put(b.getAction(), b);
    }
    private static boolean matches(IntentFilter f, Intent i) {
        return f.match(i.getAction(), i.getType(), i.getScheme(), i.getData(), i.getCategories(), "dexvm") >= 0;
    }

    /** 登録された受け手へ渡す（本物の ActivityThread.scheduleRegisteredReceiver を通す。
     *  IIntentReceiver.performReceive を直接呼ぶと、本物の LoadedApk が「raw IIntentReceiver」と wtf を出す） */
    static void deliver(IIntentReceiver r, Intent it, int code, String data, Bundle extras, boolean isSticky) throws android.os.RemoteException {
        android.app.IApplicationThread a = app();
        if (a != null) {
            a.scheduleRegisteredReceiver(r, it, code, data, extras, false, isSticky, true, 0,
                    android.app.ActivityManager.PROCESS_STATE_TOP, android.os.Process.myUid(), me());
        } else r.performReceive(it, code, data, extras, false, isSticky, 0);
    }
    static synchronized Intent register(IIntentReceiver receiver, IntentFilter filter) {
        Intent first = null;
        if (filter != null) for (Intent s : sticky.values()) if (matches(filter, s)) { first = s; break; }
        if (receiver != null && filter != null) {
            Reg r = new Reg(); r.receiver = receiver; r.filter = filter; receivers.add(r);
            if (first != null) {
                final Intent st = new Intent(first);
                try { deliver(receiver, st, 0, null, null, true); } catch (Exception ignored) {}
            }
        }
        return first == null ? null : new Intent(first);
    }
    static synchronized void unregister(IIntentReceiver receiver) {
        if (receiver == null) return;
        receivers.removeIf(r -> r.receiver.asBinder() == receiver.asBinder());
    }

    static int broadcast(Intent intent, IIntentReceiver resultTo, int resultCode, String resultData, Bundle resultExtras,
            boolean ordered, boolean isSticky) throws android.os.RemoteException {
        ArrayList<Reg> regs;
        synchronized (Components.class) {
            if (isSticky && intent.getAction() != null) sticky.put(intent.getAction(), new Intent(intent));
            regs = new ArrayList<>(receivers);
        }
        // アプリの中で登録された受け手（Context.registerReceiver）
        if (intent.getComponent() == null) {
            for (Reg r : regs) {
                if (!matches(r.filter, intent)) continue;
                try { deliver(r.receiver, new Intent(intent), resultCode, resultData, resultExtras, false); }
                catch (Exception e) { Sys.log("放送を渡せなかった: " + e); }
            }
        }
        // マニフェストの受け手（<receiver>）
        ArrayList<ReceiverInfo> list = new ArrayList<>();
        ComponentName c = intent.getComponent();
        for (PackageParser.Activity a : Apps.pkg().receivers) {
            boolean match;
            if (c != null) match = me().equals(c.getPackageName()) && a.className.equals(c.getClassName());
            else {
                match = false;
                if (intent.getPackage() != null && !intent.getPackage().equals(me())) continue;
                for (PackageParser.ActivityIntentInfo f : a.intents) if (matches(f, intent)) { match = true; break; }
            }
            if (!match) continue;
            ActivityInfo ai = PackageParser.generateActivityInfo(a, 0x80, android.content.pm.pkg.FrameworkPackageUserState.DEFAULT, 0);
            if (ai == null) continue;
            ai.applicationInfo = Apps.applicationInfo();
            Intent it = new Intent(intent);
            it.setComponent(new ComponentName(ai.packageName, ai.name));
            ReceiverInfo ri = new ReceiverInfo();
            ri.intent = it; ri.activityInfo = ai; ri.compatInfo = CompatibilityInfo.DEFAULT_COMPATIBILITY_INFO;
            ri.resultCode = resultCode; ri.data = resultData; ri.extras = resultExtras;
            ri.ordered = false; ri.sticky = false; ri.registered = false; ri.assumeDelivered = true;
            ri.sendingUser = 0; ri.sendingUid = android.os.Process.myUid(); ri.sendingPackage = me();
            list.add(ri);
        }
        if (!list.isEmpty()) app().scheduleReceiverList(list);
        // sendOrderedBroadcast の最後の受け手
        if (resultTo != null) {
            try { deliver(resultTo, new Intent(intent), resultCode, resultData, resultExtras, false); }
            catch (Exception e) { Sys.log("放送の結果を渡せなかった: " + e); }
        }
        return android.app.ActivityManager.BROADCAST_SUCCESS;
    }

    // ---------------- PendingIntent ----------------
    static final class Sender extends IIntentSender.Stub {
        final int type, requestCode;
        int flags;
        Intent[] intents;
        String[] types;
        Bundle options;
        Sender(int type, int requestCode, Intent[] intents, String[] types, int flags, Bundle options) {
            this.type = type; this.requestCode = requestCode; this.intents = intents; this.types = types; this.flags = flags; this.options = options;
        }
        boolean same(int t, int rc, Intent i) {
            return t == type && rc == requestCode && intents != null && intents.length > 0 && i != null && intents[intents.length - 1].filterEquals(i);
        }
        @Override public void send(int code, Intent intent, String resolvedType, IBinder whitelistToken, IIntentReceiver finishedReceiver,
                String requiredPermission, Bundle options) {
            try { fire(this, code, intent, finishedReceiver); } catch (android.os.RemoteException e) { throw new RuntimeException(e); }
        }
    }
    private static final ArrayList<Sender> senders = new ArrayList<>();

    static synchronized IIntentSender getSender(int type, int requestCode, Intent[] intents, String[] types, int flags, Bundle options) {
        Intent last = intents == null || intents.length == 0 ? null : intents[intents.length - 1];
        Sender found = null;
        for (Sender s : senders) if (s.same(type, requestCode, last)) { found = s; break; }
        if ((flags & android.app.PendingIntent.FLAG_NO_CREATE) != 0) return found;
        if (found != null && (flags & android.app.PendingIntent.FLAG_CANCEL_CURRENT) != 0) { senders.remove(found); found = null; }
        if (found != null) {
            if ((flags & android.app.PendingIntent.FLAG_UPDATE_CURRENT) != 0) { found.intents = copy(intents); found.types = types; }
            return found;
        }
        Sender s = new Sender(type, requestCode, copy(intents), types, flags, options);
        if ((flags & android.app.PendingIntent.FLAG_ONE_SHOT) == 0 || true) senders.add(s);
        return s;
    }
    private static Intent[] copy(Intent[] in) {
        if (in == null) return null;
        Intent[] out = new Intent[in.length];
        for (int i = 0; i < in.length; i++) out[i] = in[i] == null ? null : new Intent(in[i]);
        return out;
    }
    static void cancel(IIntentSender s) {
        java.util.ArrayList<com.android.internal.os.IResultReceiver> l;
        synchronized (Components.class) { senders.remove(s); l = cancelListeners.remove(s == null ? null : s.asBinder()); }
        // 本物: 取り消しの知らせは IResultReceiver.send(Activity.RESULT_CANCELED, null)
        if (l != null) for (com.android.internal.os.IResultReceiver r : l) try { r.send(android.app.Activity.RESULT_CANCELED, null); } catch (Exception e) { }
    }
    // --- step56k: 取り消しの知らせの受け手
    private static final HashMap<android.os.IBinder, java.util.ArrayList<com.android.internal.os.IResultReceiver>> cancelListeners = new HashMap<>();
    static synchronized boolean addCancelListener(IIntentSender s, com.android.internal.os.IResultReceiver r) {
        if (s == null || r == null) return false;
        if (!senders.contains(s)) return false;
        cancelListeners.computeIfAbsent(s.asBinder(), k -> new java.util.ArrayList<>()).add(r);
        return true;
    }
    static synchronized void removeCancelListener(IIntentSender s, com.android.internal.os.IResultReceiver r) {
        if (s == null || r == null) return;
        java.util.ArrayList<com.android.internal.os.IResultReceiver> l = cancelListeners.get(s.asBinder());
        if (l != null) l.removeIf(x -> x.asBinder() == r.asBinder());
    }
    // --- step56k: 残る放送を消す（unbroadcastIntent）
    static synchronized void unsticky(Intent intent) {
        if (intent != null && intent.getAction() != null && !Intent.ACTION_BATTERY_CHANGED.equals(intent.getAction())) sticky.remove(intent.getAction());
    }
    static Sender asSender(IIntentSender s) { return s instanceof Sender ? (Sender) s : null; }

    static int fire(Sender s, int code, Intent fillIn, IIntentReceiver finished) throws android.os.RemoteException {
        if (s == null || s.intents == null || s.intents.length == 0) return android.app.ActivityManager.START_CANCELED;
        Intent it = new Intent(s.intents[s.intents.length - 1]);
        if (fillIn != null && (s.flags & android.app.PendingIntent.FLAG_IMMUTABLE) == 0) it.fillIn(fillIn, 0);
        if ((s.flags & android.app.PendingIntent.FLAG_ONE_SHOT) != 0) cancel(s);
        switch (s.type) {
            case android.app.ActivityManager.INTENT_SENDER_BROADCAST:
                broadcast(it, finished, code, null, null, false, false);
                return 0;
            case android.app.ActivityManager.INTENT_SENDER_ACTIVITY: {
                it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                ActivityTaskManagerService atm = (ActivityTaskManagerService) ServiceManager.INSTANCE.getService("activity_task");
                int r = atm.startActivity(app(), me(), null, it, null, null, null, -1, 0, null, s.options);
                if (finished != null) deliver(finished, it, 0, null, null, false);
                return r;
            }
            case android.app.ActivityManager.INTENT_SENDER_SERVICE:
            case android.app.ActivityManager.INTENT_SENDER_FOREGROUND_SERVICE:
                startService(it);
                if (finished != null) deliver(finished, it, 0, null, null, false);
                return 0;
            default:
                Sys.log("この種類の PendingIntent はまだ動かせない: " + s.type);
                return 0;
        }
    }
}
