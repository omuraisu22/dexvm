package android.app;

/** 古い（Android 本体の）Fragment。androidx の ReportFragment が入れ物として使うだけ */
public class Fragment {
    Activity activity;
    String tag;
    public Fragment() {}
    public Activity getActivity() { return activity; }
    public String getTag() { return tag; }
    public void onActivityCreated(android.os.Bundle b) {}
    public void onStart() {}
    public void onResume() {}
    public void onPause() {}
    public void onStop() {}
    public void onDestroy() {}
}
