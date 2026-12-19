package com.example.kit;

import android.app.*;
import android.content.*;
import android.content.pm.*;
import android.database.Cursor;
import android.database.sqlite.*;
import android.graphics.*;
import android.hardware.*;
import android.hardware.camera2.CameraManager;
import android.media.*;
import android.net.*;
import android.os.*;
import android.provider.Settings;
import android.telephony.TelephonyManager;
import android.util.Log;
import android.view.WindowManager;
import android.view.inputmethod.InputMethodManager;
import java.io.*;
import java.lang.reflect.*;
import java.math.BigDecimal;
import java.security.*;
import java.security.Signature;
import android.app.job.JobScheduler;
import java.text.*;
import java.util.*;
import java.util.concurrent.*;
import java.util.zip.*;
import javax.crypto.*;
import javax.crypto.spec.*;
import org.json.JSONObject;

/** いろいろな Android の API を順に呼んで、通ったか落ちたかをログ（KIT）に出す */
public class Probe {
    interface Step { String run() throws Throwable; }
    public static int ok, fail;
    public static final StringBuilder report = new StringBuilder();

    static void t(String name, Step s) {
        try {
            String r = s.run();
            ok++;
            line("OK   " + name + (r == null ? "" : " : " + r));
        } catch (Throwable e) {
            fail++;
            Throwable c = e;
            while (c.getCause() != null && c.getCause() != c) c = c.getCause();
            line("FAIL " + name + " : " + e + (c != e ? " / cause " + c : ""));
        }
    }
    static void line(String s) { Log.i("KIT", s); report.append(s).append('\n'); }

    public static void runAll(final Activity a) {
        final Context c = a.getApplicationContext();
        t("Providers", () -> {
            StringBuilder sb = new StringBuilder();
            for (java.security.Provider p : java.security.Security.getProviders()) sb.append(p.getName()).append('(').append(p.getServices().size()).append(") ");
            return sb.toString();
        });
        t("SharedPreferences", () -> {
            SharedPreferences p = c.getSharedPreferences("kit", 0);
            p.edit().putInt("n", p.getInt("n", 0) + 1).putString("s", "あいう").commit();
            return p.getInt("n", -1) + " " + p.getString("s", "");
        });
        t("SQLite", () -> {
            SQLiteOpenHelper h = new SQLiteOpenHelper(c, "kit.db", null, 1) {
                public void onCreate(SQLiteDatabase db) { db.execSQL("create table t(id integer primary key, v text)"); }
                public void onUpgrade(SQLiteDatabase db, int o, int n) {}
            };
            SQLiteDatabase db = h.getWritableDatabase();
            ContentValues cv = new ContentValues(); cv.put("v", "hello");
            db.insert("t", null, cv);
            Cursor cur = db.rawQuery("select count(*), max(v) from t", null);
            cur.moveToFirst();
            String r = cur.getInt(0) + " " + cur.getString(1);
            cur.close(); db.close();
            return r;
        });
        t("Files", () -> {
            File f = new File(c.getFilesDir(), "a.txt");
            FileOutputStream o = new FileOutputStream(f); o.write("data".getBytes("UTF-8")); o.close();
            File cache = new File(c.getCacheDir(), "b.bin");
            new FileOutputStream(cache).close();
            File ext = c.getExternalFilesDir(null);
            return f.length() + " " + cache.exists() + " ext=" + ext;
        });
        t("GZIP+Zip", () -> {
            ByteArrayOutputStream bo = new ByteArrayOutputStream();
            GZIPOutputStream g = new GZIPOutputStream(bo); g.write(new byte[1000]); g.close();
            GZIPInputStream gi = new GZIPInputStream(new ByteArrayInputStream(bo.toByteArray()));
            int n = 0; while (gi.read() >= 0) n++;
            return bo.size() + "->" + n;
        });
        t("JSON", () -> new JSONObject("{\"a\":[1,2,{\"b\":true}]}").getJSONArray("a").getJSONObject(2).toString());
        t("Format/Locale", () -> String.format(Locale.JAPAN, "%,d %.2f", 1234567, 3.14159) + " "
                + DateFormat.getDateInstance(DateFormat.LONG, Locale.JAPAN).format(new Date(0)) + " "
                + NumberFormat.getCurrencyInstance(Locale.US).format(12.5) + " " + new BigDecimal("1.10").add(new BigDecimal("2.205")));
        t("java.time", () -> java.time.LocalDateTime.of(2026, 12, 11, 9, 0).atZone(java.time.ZoneId.of("Asia/Tokyo")).toInstant() + " "
                + java.time.format.DateTimeFormatter.ofPattern("yyyy/MM/dd E", Locale.JAPAN).format(java.time.LocalDate.of(2026, 12, 11)));
        t("Regex", () -> "a1b22c333".replaceAll("[0-9]+", "#") + " " + java.util.regex.Pattern.compile("(\\w+)@(\\w+)\\.com").matcher("x foo@bar.com").find());
        t("SHA-256", () -> {
            byte[] d = MessageDigest.getInstance("SHA-256").digest("abc".getBytes());
            return String.format("%02x%02x%02x%02x", d[0], d[1], d[2], d[3]);
        });
        t("AES-GCM", () -> {
            KeyGenerator kg = KeyGenerator.getInstance("AES"); kg.init(256);
            SecretKey k = kg.generateKey();
            Cipher ci = Cipher.getInstance("AES/GCM/NoPadding");
            byte[] iv = new byte[12]; new SecureRandom().nextBytes(iv);
            ci.init(Cipher.ENCRYPT_MODE, k, new GCMParameterSpec(128, iv));
            byte[] e = ci.doFinal("secret".getBytes());
            ci.init(Cipher.DECRYPT_MODE, k, new GCMParameterSpec(128, iv));
            return new String(ci.doFinal(e));
        });
        t("HMAC+RSA", () -> {
            Mac m = Mac.getInstance("HmacSHA256"); m.init(new SecretKeySpec(new byte[32], "HmacSHA256"));
            KeyPairGenerator g = KeyPairGenerator.getInstance("RSA"); g.initialize(1024);
            KeyPair kp = g.generateKeyPair();
            Signature s = Signature.getInstance("SHA256withRSA"); s.initSign(kp.getPrivate()); s.update(new byte[4]);
            byte[] sig = s.sign();
            s.initVerify(kp.getPublic()); s.update(new byte[4]);
            return m.doFinal(new byte[3]).length + " " + s.verify(sig);
        });
        t("AndroidKeyStore", () -> {
            KeyStore ks = KeyStore.getInstance("AndroidKeyStore"); ks.load(null);
            KeyGenerator kg = KeyGenerator.getInstance("AES", "AndroidKeyStore");
            kg.init(new android.security.keystore.KeyGenParameterSpec.Builder("kitkey",
                    android.security.keystore.KeyProperties.PURPOSE_ENCRYPT | android.security.keystore.KeyProperties.PURPOSE_DECRYPT)
                    .setBlockModes("GCM").setEncryptionPaddings("NoPadding").build());
            kg.generateKey();
            return "aliases=" + Collections.list(ks.aliases());
        });
        t("Base64", () -> android.util.Base64.encodeToString("DexVM".getBytes(), android.util.Base64.NO_WRAP));
        t("XmlPullParser", () -> {
            org.xmlpull.v1.XmlPullParser x = android.util.Xml.newPullParser();
            x.setInput(new StringReader("<a><b k='v'/></a>"));
            int n = 0; while (x.next() != org.xmlpull.v1.XmlPullParser.END_DOCUMENT) n++;
            return "events=" + n;
        });
        t("Proxy+annotations", () -> {
            Runnable r = (Runnable) java.lang.reflect.Proxy.newProxyInstance(Probe.class.getClassLoader(), new Class<?>[]{Runnable.class},
                    (p, m, args) -> null);
            r.run();
            Method m = Probe.class.getDeclaredMethod("line", String.class);
            return "proxy ok, " + m.getName() + " " + Modifier.isStatic(m.getModifiers());
        });
        t("Threads", () -> {
            ExecutorService ex = Executors.newFixedThreadPool(3);
            List<Future<Integer>> fs = new ArrayList<>();
            for (int i = 0; i < 6; i++) { final int k = i; fs.add(ex.submit(() -> { Thread.sleep(5); return k * k; })); }
            int s = 0; for (Future<Integer> f : fs) s += f.get(5, TimeUnit.SECONDS);
            ex.shutdown();
            final CountDownLatch l = new CountDownLatch(1);
            HandlerThread ht = new HandlerThread("kit"); ht.start();
            new Handler(ht.getLooper()).post(l::countDown);
            boolean got = l.await(5, TimeUnit.SECONDS); ht.quitSafely();
            return s + " " + got;
        });
        t("Bitmap", () -> {
            Bitmap b = Bitmap.createBitmap(64, 64, Bitmap.Config.ARGB_8888);
            Canvas cv = new Canvas(b); Paint p = new Paint(Paint.ANTI_ALIAS_FLAG); p.setColor(Color.RED);
            cv.drawCircle(32, 32, 20, p);
            ByteArrayOutputStream bo = new ByteArrayOutputStream();
            b.compress(Bitmap.CompressFormat.PNG, 100, bo);
            Bitmap back = BitmapFactory.decodeByteArray(bo.toByteArray(), 0, bo.size());
            ByteArrayOutputStream jo = new ByteArrayOutputStream();
            b.compress(Bitmap.CompressFormat.JPEG, 80, jo);
            return Integer.toHexString(back.getPixel(32, 32)) + " png=" + bo.size() + " jpg=" + jo.size();
        });
        t("Typeface/measure", () -> {
            Paint p = new Paint(); p.setTypeface(Typeface.create("sans-serif-medium", Typeface.BOLD)); p.setTextSize(40);
            return "w=" + p.measureText("Hello 日本語");
        });
        t("MediaPlayer", () -> {
            MediaPlayer mp = MediaPlayer.create(c, R.raw.beep);
            if (mp == null) return "create returned null";
            int d = mp.getDuration(); mp.start(); boolean playing = mp.isPlaying(); mp.release();
            return "duration=" + d + " playing=" + playing;
        });
        t("SoundPool", () -> {
            SoundPool sp = new SoundPool.Builder().setMaxStreams(2).build();
            int id = sp.load(c, R.raw.beep, 1);
            int st = sp.play(id, 1, 1, 0, 0, 1);
            sp.release();
            return "id=" + id + " stream=" + st;
        });
        t("ToneGenerator", () -> { ToneGenerator g = new ToneGenerator(AudioManager.STREAM_MUSIC, 50); boolean r = g.startTone(ToneGenerator.TONE_PROP_BEEP, 50); g.release(); return "" + r; });
        t("AudioManager", () -> {
            AudioManager am = (AudioManager) c.getSystemService(Context.AUDIO_SERVICE);
            return "vol=" + am.getStreamVolume(AudioManager.STREAM_MUSIC) + "/" + am.getStreamMaxVolume(AudioManager.STREAM_MUSIC) + " mode=" + am.getRingerMode();
        });
        t("Vibrator", () -> {
            Vibrator v = (Vibrator) c.getSystemService(Context.VIBRATOR_SERVICE);
            v.vibrate(VibrationEffect.createOneShot(30, VibrationEffect.DEFAULT_AMPLITUDE));
            return "has=" + v.hasVibrator();
        });
        t("Sensors", () -> {
            SensorManager sm = (SensorManager) c.getSystemService(Context.SENSOR_SERVICE);
            List<Sensor> l = sm.getSensorList(Sensor.TYPE_ALL);
            Sensor acc = sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER);
            if (acc != null) sm.registerListener(new SensorEventListener() {
                public void onSensorChanged(SensorEvent e) {}
                public void onAccuracyChanged(Sensor s, int a) {}
            }, acc, SensorManager.SENSOR_DELAY_UI);
            return l.size() + " sensors, accel=" + (acc != null);
        });
        t("Clipboard", () -> {
            ClipboardManager cm = (ClipboardManager) c.getSystemService(Context.CLIPBOARD_SERVICE);
            cm.setPrimaryClip(ClipData.newPlainText("k", "copied!"));
            return String.valueOf(cm.getPrimaryClip().getItemAt(0).getText());
        });
        t("Notification", () -> {
            NotificationManager nm = (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
            nm.createNotificationChannel(new NotificationChannel("kit", "Kit", NotificationManager.IMPORTANCE_DEFAULT));
            Notification n = new Notification.Builder(c, "kit").setContentTitle("Kit").setContentText("hello").setSmallIcon(R.drawable.ic_dot).build();
            nm.notify(1, n);
            return "enabled=" + nm.areNotificationsEnabled();
        });
        t("AlarmManager", () -> {
            AlarmManager am = (AlarmManager) c.getSystemService(Context.ALARM_SERVICE);
            PendingIntent pi = PendingIntent.getBroadcast(c, 0, new Intent("com.example.kit.ALARM"), PendingIntent.FLAG_IMMUTABLE);
            am.set(AlarmManager.RTC, System.currentTimeMillis() + 60000, pi);
            return "set";
        });
        t("JobScheduler", () -> {
            JobScheduler js = (JobScheduler) c.getSystemService(Context.JOB_SCHEDULER_SERVICE);
            return "pending=" + js.getAllPendingJobs().size();
        });
        t("Connectivity", () -> {
            ConnectivityManager cm = (ConnectivityManager) c.getSystemService(Context.CONNECTIVITY_SERVICE);
            Network n = cm.getActiveNetwork();
            NetworkCapabilities nc = n == null ? null : cm.getNetworkCapabilities(n);
            NetworkInfo ni = cm.getActiveNetworkInfo();
            return "net=" + n + " internet=" + (nc != null && nc.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)) + " info=" + (ni != null && ni.isConnected());
        });
        t("WifiManager", () -> { android.net.wifi.WifiManager w = (android.net.wifi.WifiManager) c.getSystemService(Context.WIFI_SERVICE); return "enabled=" + w.isWifiEnabled(); });
        t("Location", () -> {
            android.location.LocationManager lm = (android.location.LocationManager) c.getSystemService(Context.LOCATION_SERVICE);
            return "providers=" + lm.getProviders(false) + " gps=" + lm.isProviderEnabled("gps");
        });
        t("Telephony", () -> {
            TelephonyManager tm = (TelephonyManager) c.getSystemService(Context.TELEPHONY_SERVICE);
            return "op=" + tm.getNetworkOperatorName() + " country=" + tm.getSimCountryIso() + " phoneType=" + tm.getPhoneType();
        });
        t("PowerManager", () -> {
            PowerManager pm = (PowerManager) c.getSystemService(Context.POWER_SERVICE);
            PowerManager.WakeLock wl = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "kit:w"); wl.acquire(1000); wl.release();
            return "interactive=" + pm.isInteractive() + " saver=" + pm.isPowerSaveMode();
        });
        t("Battery", () -> {
            Intent b = c.registerReceiver(null, new IntentFilter(Intent.ACTION_BATTERY_CHANGED));
            BatteryManager bm = (BatteryManager) c.getSystemService(Context.BATTERY_SERVICE);
            return "level=" + (b == null ? "?" : b.getIntExtra("level", -1)) + " cap=" + bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY);
        });
        t("Keyguard", () -> "locked=" + ((KeyguardManager) c.getSystemService(Context.KEYGUARD_SERVICE)).isKeyguardLocked());
        t("Display", () -> {
            android.util.DisplayMetrics dm = a.getResources().getDisplayMetrics();
            WindowManager wm = a.getWindowManager();
            return dm.widthPixels + "x" + dm.heightPixels + "@" + dm.densityDpi + " bounds=" + wm.getCurrentWindowMetrics().getBounds()
                    + " rate=" + a.getDisplay().getRefreshRate();
        });
        t("PackageManager", () -> {
            PackageManager pm = c.getPackageManager();
            PackageInfo pi = pm.getPackageInfo(c.getPackageName(), PackageManager.GET_ACTIVITIES);
            List<ResolveInfo> l = pm.queryIntentActivities(new Intent(Intent.ACTION_VIEW, Uri.parse("https://example.com")), 0);
            return pi.versionName + " acts=" + pi.activities.length + " browsers=" + l.size() + " installed=" + pm.getInstalledPackages(0).size()
                    + " feature(camera)=" + pm.hasSystemFeature(PackageManager.FEATURE_CAMERA_ANY);
        });
        t("ActivityManager", () -> {
            ActivityManager am = (ActivityManager) c.getSystemService(Context.ACTIVITY_SERVICE);
            ActivityManager.MemoryInfo mi = new ActivityManager.MemoryInfo(); am.getMemoryInfo(mi);
            return "mem=" + (mi.totalMem >> 20) + "MB class=" + am.getMemoryClass() + " procs=" + am.getRunningAppProcesses().size() + " lowram=" + am.isLowRamDevice();
        });
        t("Settings.Secure", () -> "id=" + Settings.Secure.getString(c.getContentResolver(), Settings.Secure.ANDROID_ID)
                + " anim=" + Settings.Global.getFloat(c.getContentResolver(), Settings.Global.ANIMATOR_DURATION_SCALE, -1));
        t("Build", () -> Build.MANUFACTURER + " " + Build.MODEL + " sdk=" + Build.VERSION.SDK_INT + " abis=" + Arrays.toString(Build.SUPPORTED_ABIS));
        t("Environment", () -> Environment.getExternalStorageState() + " " + Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS));
        t("MediaStore query", () -> {
            Cursor cur = c.getContentResolver().query(android.provider.MediaStore.Images.Media.EXTERNAL_CONTENT_URI, null, null, null, null);
            int n = cur == null ? -1 : cur.getCount(); if (cur != null) cur.close();
            return "rows=" + n;
        });
        t("Camera2", () -> "ids=" + Arrays.toString(((CameraManager) c.getSystemService(Context.CAMERA_SERVICE)).getCameraIdList()));
        t("Bluetooth", () -> { android.bluetooth.BluetoothManager bm = (android.bluetooth.BluetoothManager) c.getSystemService(Context.BLUETOOTH_SERVICE); return "adapter=" + (bm == null ? null : bm.getAdapter()); });
        t("AccountManager", () -> "accounts=" + AccountManagerHelper.count(c));
        t("InputMethodManager", () -> "imm=" + (((InputMethodManager) c.getSystemService(Context.INPUT_METHOD_SERVICE)) != null));
        t("UsageStats/Storage", () -> {
            android.os.storage.StorageManager sm = (android.os.storage.StorageManager) c.getSystemService(Context.STORAGE_SERVICE);
            StatFs fs = new StatFs(c.getFilesDir().getPath());
            return "volumes=" + sm.getStorageVolumes().size() + " free=" + (fs.getAvailableBytes() >> 20) + "MB";
        });
        t("Intent VIEW", () -> {
            Intent i = new Intent(Intent.ACTION_VIEW, Uri.parse("https://example.com"));
            return "resolves=" + (i.resolveActivity(c.getPackageManager()) != null);
        });
        t("Geocoder", () -> "present=" + android.location.Geocoder.isPresent());
        t("TextToSpeech", () -> { new android.speech.tts.TextToSpeech(c, st -> line("TTS init " + st)); return "created"; });
        t("WebView", () -> {
            android.webkit.WebView w = new android.webkit.WebView(a);
            w.getSettings().setJavaScriptEnabled(true);
            w.loadData("<b>hi</b>", "text/html", "utf-8");
            return "ua=" + w.getSettings().getUserAgentString();
        });
        t("CookieManager", () -> { android.webkit.CookieManager.getInstance().setCookie("https://example.com", "a=b"); return android.webkit.CookieManager.getInstance().getCookie("https://example.com"); });
        // 本物の Android と同じく、通信は main スレッドの外で
        new Thread(() -> t("HttpURLConnection (thread)", () -> {
            java.net.HttpURLConnection h = (java.net.HttpURLConnection) new java.net.URL("https://example.com/").openConnection();
            h.setConnectTimeout(8000); h.setReadTimeout(8000);
            int code = h.getResponseCode(); h.disconnect();
            return "code=" + code;
        })).start();
        t("ICU tz", () -> System.getProperty("android.icu.impl.ICUBinary.dataPath") + " ids=" + android.icu.util.TimeZone.getAvailableIDs().length
                + " default=" + java.util.TimeZone.getDefault().getID());
        t("Service start/bind", () -> {
            c.startService(new Intent(c, KitService.class).putExtra("x", "1"));
            boolean b = c.bindService(new Intent(c, KitService.class), new android.content.ServiceConnection() {
                @Override public void onServiceConnected(android.content.ComponentName n, android.os.IBinder s) {
                    line("ASYNC OK   Service bound: " + ((KitService.Local) s).hello());
                    c.unbindService(this);
                }
                @Override public void onServiceDisconnected(android.content.ComponentName n) {}
            }, Context.BIND_AUTO_CREATE);
            return "bind=" + b;
        });
        t("Broadcast", () -> {
            android.content.IntentFilter f = new android.content.IntentFilter("com.example.kit.PING");
            android.content.BroadcastReceiver r = new android.content.BroadcastReceiver() {
                @Override public void onReceive(Context x, Intent i) { line("ASYNC OK   dynamic receiver " + i.getAction()); }
            };
            if (android.os.Build.VERSION.SDK_INT >= 33) c.registerReceiver(r, f, Context.RECEIVER_NOT_EXPORTED); else c.registerReceiver(r, f);
            c.sendBroadcast(new Intent("com.example.kit.PING").setPackage(c.getPackageName()));
            Intent bat = c.registerReceiver(null, new android.content.IntentFilter(Intent.ACTION_BATTERY_CHANGED));
            return "battery=" + (bat == null ? "null" : bat.getIntExtra("level", -1));
        });
        t("PendingIntent+Alarm", () -> {
            android.app.PendingIntent pi = android.app.PendingIntent.getBroadcast(c, 1, new Intent("com.example.kit.PING").setPackage(c.getPackageName()), android.app.PendingIntent.FLAG_IMMUTABLE);
            ((android.app.AlarmManager) c.getSystemService(Context.ALARM_SERVICE)).set(android.app.AlarmManager.ELAPSED_REALTIME, android.os.SystemClock.elapsedRealtime() + 500, pi);
            return "pi=" + (pi != null);
        });
        t("KeyStore AES-GCM", () -> {
            javax.crypto.KeyGenerator g = javax.crypto.KeyGenerator.getInstance("AES", "AndroidKeyStore");
            g.init(new android.security.keystore.KeyGenParameterSpec.Builder("kit", android.security.keystore.KeyProperties.PURPOSE_ENCRYPT | android.security.keystore.KeyProperties.PURPOSE_DECRYPT)
                    .setBlockModes("GCM").setEncryptionPaddings("NoPadding").setKeySize(256).build());
            javax.crypto.SecretKey k = g.generateKey();
            Cipher ci = Cipher.getInstance("AES/GCM/NoPadding"); ci.init(Cipher.ENCRYPT_MODE, k);
            byte[] ct = ci.doFinal("secret".getBytes());
            java.security.KeyStore ks = java.security.KeyStore.getInstance("AndroidKeyStore"); ks.load(null);
            Cipher d = Cipher.getInstance("AES/GCM/NoPadding"); d.init(Cipher.DECRYPT_MODE, ks.getKey("kit", null), new GCMParameterSpec(128, ci.getIV()));
            return new String(d.doFinal(ct)) + " aliases=" + java.util.Collections.list(ks.aliases());
        });
        t("ECDSA+ECDH", () -> {
            java.security.KeyPairGenerator g = java.security.KeyPairGenerator.getInstance("EC"); g.initialize(new java.security.spec.ECGenParameterSpec("secp256r1"));
            java.security.KeyPair ka = g.generateKeyPair(), kb = g.generateKeyPair();
            java.security.Signature s = java.security.Signature.getInstance("SHA256withECDSA"); s.initSign(ka.getPrivate()); s.update("m".getBytes());
            byte[] sig = s.sign();
            s.initVerify(ka.getPublic()); s.update("m".getBytes());
            javax.crypto.KeyAgreement x = javax.crypto.KeyAgreement.getInstance("ECDH"); x.init(ka.getPrivate()); x.doPhase(kb.getPublic(), true);
            javax.crypto.KeyAgreement y = javax.crypto.KeyAgreement.getInstance("ECDH"); y.init(kb.getPrivate()); y.doPhase(ka.getPublic(), true);
            java.security.PublicKey re = java.security.KeyFactory.getInstance("EC").generatePublic(new java.security.spec.X509EncodedKeySpec(ka.getPublic().getEncoded()));
            return "verify=" + s.verify(sig) + " ecdh=" + java.util.Arrays.equals(x.generateSecret(), y.generateSecret()) + " reenc=" + re.equals(ka.getPublic());
        });
        t("ServiceLoader", () -> { int n = 0; for (Object o : ServiceLoader.load(java.nio.charset.spi.CharsetProvider.class)) n++; return "n=" + n; });
        t("Charset", () -> new String("日本".getBytes("Shift_JIS"), "Shift_JIS") + " " + java.nio.charset.Charset.isSupported("EUC-JP"));
        t("UUID/Random", () -> UUID.randomUUID().toString().length() + " " + new Random(1).nextInt(100));
    }
}
