package android.content.pm;

import android.os.Bundle;

public class PackageItemInfo {
    public String name, packageName;
    public int labelRes, icon, logo, banner;
    public CharSequence nonLocalizedLabel;
    public Bundle metaData;
    public PackageItemInfo() {}
    public PackageItemInfo(PackageItemInfo o) { name = o.name; packageName = o.packageName; labelRes = o.labelRes; icon = o.icon; nonLocalizedLabel = o.nonLocalizedLabel; metaData = o.metaData; }
    public CharSequence loadLabel(PackageManager pm) { return nonLocalizedLabel != null ? nonLocalizedLabel : (name != null ? name : packageName); }
    public android.graphics.drawable.Drawable loadIcon(PackageManager pm) { return null; }
    public android.content.res.XmlResourceParser loadXmlMetaData(PackageManager pm, String n) { return null; }
}
