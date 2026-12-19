package dexvm.sys;

import android.os.IBinder;
import android.os.IServiceManager;
import android.os.Service;
import android.os.ServiceWithMetadata;
import java.util.HashMap;

/**
 * 本物の servicemanager の代わり。名前 → にせのシステムの係（Java の Binder。同じプロセスの中なので、呼び出しはそのまま Java のメソッド）。
 * 係は初めて頼まれたときに作る。
 */
public abstract class ServiceManager extends ServiceManagerDefaults {
    public static final ServiceManager INSTANCE = (ServiceManager) Sys.make("dexvm.sys.ServiceManager");

    private final HashMap<String, IBinder> services = new HashMap<>();
    /** 無かった係（ログは 1 回だけ） */
    private final java.util.HashSet<String> missing = new java.util.HashSet<>();
    /** 名前 → 係のクラス */
    private static final String[][] CLASSES = {
        { "activity", "dexvm.sys.ActivityManagerService" },
        { "activity_task", "dexvm.sys.ActivityTaskManagerService" },
        { "package", "dexvm.sys.PackageManagerService" },
        { "display", "dexvm.sys.DisplayManagerService" },
        { "permissionmgr", "dexvm.sys.PermissionManagerService" },
        { "user", "dexvm.sys.UserManagerService" },
        { "window", "dexvm.sys.WindowManagerService" },
        { "input_method", "dexvm.sys.InputMethodManagerService" },
        { "accessibility", "dexvm.sys.AccessibilityManagerService" },
        { "input", "dexvm.sys.InputManagerService" },
        { "audio", "dexvm.sys.AudioService" },
        { "content", "dexvm.sys.ContentService" },
        { "uimode", "dexvm.sys.UiModeManagerService" },
        { "locale", "dexvm.sys.LocaleManagerService" },
        { "media_session", "dexvm.sys.MediaSessionService" },
        { "textservices", "dexvm.sys.TextServicesManagerService" },
        { "voiceinteraction", "dexvm.sys.VoiceInteractionManagerService" },
        { "sensitive_content_protection_service", "dexvm.sys.SensitiveContentProtectionService" },
        { "mount", "dexvm.sys.StorageManagerService" },
        { "notification", "dexvm.sys.NotificationManagerService" },
        { "appops", "dexvm.sys.AppOpsService" },
        { "batteryproperties", "dexvm.sys.BatteryService" },
        { "batterystats", "dexvm.sys.BatteryStatsService" },
        { "jobscheduler", "dexvm.sys.JobSchedulerService" },
        { "connectivity", "dexvm.sys.ConnectivityService" },
        { "clipboard", "dexvm.sys.ClipboardService" },
        { "alarm", "dexvm.sys.AlarmManagerService" },
        { "power", "dexvm.sys.PowerManagerService" },
        { "trust", "dexvm.sys.TrustManagerService" },
        { "account", "dexvm.sys.AccountManagerService" },
        { "location", "dexvm.sys.LocationManagerService" },
        { "wifi", "dexvm.sys.WifiService" },
        { "thermalservice", "dexvm.sys.ThermalService" },
        { "webviewupdate", "dexvm.sys.WebViewUpdateService" },
        { "uri_grants", "dexvm.sys.UriGrantsManagerService" },
    };

    private IBinder lookup(String name) {
        IBinder b = services.get(name);
        if (b != null) return b;
        for (String[] e : CLASSES) {
            if (e[0].equals(name)) {
                b = (IBinder) Sys.make(e[1]);
                services.put(name, b);
                return b;
            }
        }
        if (missing.add(name)) Sys.log("無いシステムの係: " + name);
        return null;
    }

    @Override public IBinder getService(String name) { return lookup(name); }
    @Override public IBinder checkService(String name) { return lookup(name); }
    @Override public Service getService2(String name) { return wrap(lookup(name)); }
    @Override public Service checkService2(String name) { return wrap(lookup(name)); }
    private static Service wrap(IBinder b) {
        ServiceWithMetadata m = new ServiceWithMetadata();
        m.service = b;
        return Service.serviceWithMetadata(m);
    }
    @Override public void addService(String name, IBinder service, boolean allowIsolated, int dumpPriority) { services.put(name, service); }
    @Override public String[] listServices(int dumpPriority) { return services.keySet().toArray(new String[0]); }
    @Override public boolean isDeclared(String name) { return lookup(name) != null; }
}
