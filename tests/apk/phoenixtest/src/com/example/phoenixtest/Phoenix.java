package com.example.phoenixtest;
import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
import android.util.Log;
public class Phoenix extends Activity {
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        Log.i("phoenixtest", "phoenix onCreate");
        android.os.Process.killProcess(getIntent().getIntExtra("pid", -1));
        Log.i("phoenixtest", "phoenix after kill");
        Intent[] intents = getIntent().<Intent>getParcelableArrayListExtra("restart").toArray(new Intent[0]);
        startActivities(intents);
        finish();
        Runtime.getRuntime().exit(0);
    }
}
