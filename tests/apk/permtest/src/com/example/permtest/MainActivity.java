package com.example.permtest;
import android.app.Activity; import android.os.Bundle; import android.util.Log; import android.content.pm.PackageInfo; import android.content.pm.PackageManager;
public class MainActivity extends Activity {
  public static void boom() { throw new IllegalStateException("x"); }
  public void boom2() { throw new SecurityException("y"); }
  static void p(String s) { Log.i("PT", s); }
  @Override protected void onCreate(Bundle b) {
    super.onCreate(b);
    String[] ps = { "android.permission.INTERNET", "android.permission.CAMERA", "android.permission.DUMP", "android.permission.REBOOT", "android.permission.SYSTEM_ALERT_WINDOW", "android.permission.READ_LOGS", "com.example.custom.PERM" };
    for (String s : ps) p("self " + s.substring(s.lastIndexOf('.') + 1) + " " + checkSelfPermission(s) + " pm " + getPackageManager().checkPermission(s, getPackageName()));
    try {
      PackageInfo pi = getPackageManager().getPackageInfo(getPackageName(), PackageManager.GET_PERMISSIONS);
      for (int i = 0; i < pi.requestedPermissions.length; i++) { String s = pi.requestedPermissions[i]; p("flag " + s.substring(s.lastIndexOf('.') + 1) + " granted=" + ((pi.requestedPermissionsFlags[i] & PackageInfo.REQUESTED_PERMISSION_GRANTED) != 0)); }
    } catch (Throwable t) { p("pkginfo error " + t); }
    try { ((android.os.PowerManager) getSystemService(POWER_SERVICE)).reboot(null); p("reboot returned (bad)"); }
    catch (SecurityException e) { p("reboot SecurityException: " + e.getMessage()); }
    catch (Throwable t) { p("reboot other " + t); }
    try { Object am = Class.forName("android.app.ActivityManager").getMethod("getService").invoke(null);
      am.getClass().getMethod("setAlwaysFinish", boolean.class).invoke(am, true); p("setAlwaysFinish returned (bad)"); }
    catch (java.lang.reflect.InvocationTargetException e) { p("setAlwaysFinish " + e.getCause().getClass().getSimpleName()); }
    catch (Throwable t) { p("setAlwaysFinish other " + t); }
    try { MainActivity.class.getDeclaredMethod("boom").invoke(null); p("boom returned"); }
    catch (java.lang.reflect.InvocationTargetException e) { p("boom wrapped " + e.getCause()); }
    catch (Throwable t) { p("boom unwrapped " + t); }
    try { MainActivity.class.getDeclaredMethod("boom2").invoke(new MainActivity()); p("boom2 returned"); }
    catch (java.lang.reflect.InvocationTargetException e) { p("boom2 wrapped " + e.getCause()); }
    catch (Throwable t) { p("boom2 unwrapped " + t); }
    try { Object nm = Class.forName("android.app.NotificationManager").getMethod("getService").invoke(null);
      nm.getClass().getMethod("getAllowedClassificationTypes").invoke(nm); p("sysonly returned (bad)"); }
    catch (java.lang.reflect.InvocationTargetException e) { p("sysonly " + e.getCause()); }
    catch (Throwable t) { p("sysonly other " + t); }
    p("PT: done");
  }
}
