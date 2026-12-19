package com.example.kit;
import android.app.Application;
import android.util.Log;
import androidx.work.*;
public class KitApp extends Application implements Configuration.Provider {
    @Override public void onCreate() { super.onCreate(); Log.i("KIT", "Application.onCreate"); }
    @Override public Configuration getWorkManagerConfiguration() { return new Configuration.Builder().build(); }
}
