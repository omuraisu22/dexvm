package androidx.appcompat.app;

import android.os.Bundle;
import android.view.MenuItem;
import androidx.fragment.app.FragmentActivity;

/**
 * DexVM 版の AppCompatActivity。本物は AppCompatDelegate（テーマ・自前の帯・部品の差し替え）を通るが、
 * DexVM ではふつうの Activity の帯と部品をそのまま使う。土台の FragmentActivity（lifecycle・Fragment）はアプリの中の本物
 */
public class AppCompatActivity extends FragmentActivity {
    private ActionBar supportBar;

    public AppCompatActivity() { super(); }
    public AppCompatActivity(int contentLayoutId) { super(contentLayoutId); }

    public ActionBar getSupportActionBar() {
        if (supportBar == null) {
            android.app.ActionBar b = getActionBar();
            if (b != null) supportBar = new ActionBar(b);
        }
        return supportBar;
    }

    /** Toolbar を帯として使う（DexVM は画面の上の帯に題名などを出す） */
    public void setSupportActionBar(androidx.appcompat.widget.Toolbar toolbar) {
        if (toolbar != null) toolbar.attachTo(this);
    }

    public boolean onSupportNavigateUp() {
        if (getParentActivityIntentCompat()) { finish(); return true; }
        return false;
    }
    private boolean getParentActivityIntentCompat() { return true; }

    @Override
    public boolean onOptionsItemSelected(MenuItem item) {
        if (item.getItemId() == android.R.id.home) {
            if (super.onOptionsItemSelected(item)) return true;
            return onSupportNavigateUp();
        }
        return super.onOptionsItemSelected(item);
    }

    public boolean supportRequestWindowFeature(int featureId) { return requestWindowFeature(featureId); }
    public void supportInvalidateOptionsMenu() { invalidateOptionsMenu(); }
    public AppCompatDelegate getDelegate() { return AppCompatDelegate.INSTANCE; }
    public void onSupportActionModeStarted(androidx.appcompat.view.ActionMode mode) {}
    public void onSupportActionModeFinished(androidx.appcompat.view.ActionMode mode) {}
}
