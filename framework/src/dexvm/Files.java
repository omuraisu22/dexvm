package dexvm;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileNotFoundException;
import java.io.FileOutputStream;

/** Context.openFileInput / openFileOutput の中身 */
public final class Files {
    public static FileInputStream openIn(String path) throws FileNotFoundException { return new FileInputStream(new File(path)); }
    public static FileOutputStream openOut(String path, boolean append) throws FileNotFoundException {
        File f = new File(path); File d = f.getParentFile(); if (d != null) d.mkdirs();
        return new FileOutputStream(f, append);
    }
}
