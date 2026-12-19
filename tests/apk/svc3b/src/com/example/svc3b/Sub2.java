package com.example.svc3b;
public class Sub2 extends android.app.Activity {
    @Override protected void onCreate(android.os.Bundle b) {
        super.onCreate(b);
        android.util.Log.i("PT", "Sub2 created extra=" + getIntent().getStringExtra("x") + " fill=" + getIntent().getStringExtra("f"));
        setResult(RESULT_OK, new android.content.Intent().putExtra("r", "ok2"));
        finish();
    }
}
