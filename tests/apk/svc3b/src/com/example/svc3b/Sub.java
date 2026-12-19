package com.example.svc3b;
public class Sub extends android.app.Activity {
    @Override protected void onCreate(android.os.Bundle b) { super.onCreate(b); android.util.Log.i("PT", "Sub created"); }
    @Override protected void onDestroy() { super.onDestroy(); android.util.Log.i("PT", "Sub destroyed"); }
}
