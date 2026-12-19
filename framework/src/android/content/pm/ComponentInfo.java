package android.content.pm;

public class ComponentInfo extends PackageItemInfo {
    public ApplicationInfo applicationInfo;
    public String processName, splitName;
    public boolean enabled = true, exported, directBootAware;
    public int descriptionRes;
    public ComponentInfo() {}
    public boolean isEnabled() { return enabled; }
}
