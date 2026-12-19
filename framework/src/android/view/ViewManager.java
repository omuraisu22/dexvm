package android.view;
public interface ViewManager {
    void addView(View v, ViewGroup.LayoutParams lp);
    void updateViewLayout(View v, ViewGroup.LayoutParams lp);
    void removeView(View v);
}
