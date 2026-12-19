package com.android.org.conscrypt;

import java.io.File;

/** Conscrypt の証明書の置き場所（ユーザーが足した証明書）。DexVM は https の確認を iPad 側でするので、場所だけ覚える */
public class TrustedCertificateStore {
    private static File defaultUserDirectory;
    public static void setDefaultUserDirectory(File root) { defaultUserDirectory = root; }
}
