package android.os;

/** 使う人（ユーザー）の情報。DexVM は持ち主 1 人だけ・制限なし */
public class UserManager {
    public UserManager() {}
    public boolean isUserUnlocked() { return true; }
    public boolean isUserUnlocked(UserHandle u) { return true; }
    public boolean isDemoUser() { return false; }
    public boolean isManagedProfile() { return false; }
    public boolean isSystemUser() { return true; }
    public boolean isUserAGoat() { return false; }
    public boolean isQuietModeEnabled(UserHandle u) { return false; }
    public boolean hasUserRestriction(String r) { return false; }
    public Bundle getUserRestrictions() { return new Bundle(); }
    public Bundle getApplicationRestrictions(String pkg) { return new Bundle(); }
    public long getSerialNumberForUser(UserHandle u) { return 0; }
    public int getUserCount() { return 1; }
    public String getUserName() { return "Owner"; }
    public static boolean supportsMultipleUsers() { return false; }
}
