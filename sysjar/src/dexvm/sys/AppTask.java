package dexvm.sys;

import android.app.ActivityManager;
import android.app.IAppTask;
import android.content.ComponentName;

/** アプリのタスク（本物の AppTaskImpl）。DexVM はタスクが 1 つだけで、中身は ActivityClientController の積み重ね */
public abstract class AppTask extends AppTaskDefaults {
    static final int TASK_ID = 1;

    static void fill(android.app.TaskInfo t) {
        java.util.ArrayList<ActivityClientController.Rec> st = ActivityClientController.stack;
        t.taskId = TASK_ID;
        t.isRunning = !st.isEmpty();
        t.numActivities = st.size();
        if (!st.isEmpty()) {
            ActivityClientController.Rec base = st.get(0), top = st.get(st.size() - 1);
            t.baseIntent = base.intent;
            t.baseActivity = new ComponentName(base.info.packageName, base.info.name);
            t.topActivity = new ComponentName(top.info.packageName, top.info.name);
            t.origActivity = t.baseActivity;
            t.topActivityInfo = top.info;
        }
    }
    @Override public ActivityManager.RecentTaskInfo getTaskInfo() {
        ActivityManager.RecentTaskInfo r = new ActivityManager.RecentTaskInfo();
        fill(r);
        r.persistentId = TASK_ID;
        return r;
    }
    @Override public void moveToFront(android.app.IApplicationThread t, String pkg) {}
    @Override public void setExcludeFromRecents(boolean b) {}
    // step51: タスクを閉じる = 積み重ねの Activity を上から全部終える
    @Override public void finishAndRemoveTask() {
        ActivityClientController acc = ActivityClientController.get();
        while (true) {
            android.os.IBinder t;
            synchronized (ActivityClientController.class) {
                java.util.ArrayList<ActivityClientController.Rec> st = ActivityClientController.stack;
                if (st.isEmpty()) return;
                t = st.get(st.size() - 1).token;
            }
            if (!acc.finishActivity(t, 0, null, 0)) return;
        }
    }
    // step56j: このタスクの中で Activity を開く（本物と同じく、開く仕事は ActivityTaskManager に任せる）
    @Override public int startActivity(android.os.IBinder whoThread, String callingPackage, String featureId, android.content.Intent intent,
            String resolvedType, android.os.Bundle options) {
        ActivityTaskManagerService atm = (ActivityTaskManagerService) ServiceManager.INSTANCE.getService("activity_task");
        return atm.startActivity(android.app.IApplicationThread.Stub.asInterface(whoThread), callingPackage, featureId, intent, resolvedType,
                null, null, -1, 0, null, options);
    }
}
