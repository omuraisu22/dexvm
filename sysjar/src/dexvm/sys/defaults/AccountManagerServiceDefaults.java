package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（AccountManagerService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class AccountManagerServiceDefaults extends android.accounts.IAccountManager.Stub {
    protected AccountManagerServiceDefaults() { super(); }
    @Override public void addSharedAccountsFromParentUser(int p0, int p1, java.lang.String p2) { throw DefHit.deny("AccountManagerService.addSharedAccountsFromParentUser", "android.permission.MANAGE_USERS"); }
    @Override public void copyAccountToUser(android.accounts.IAccountManagerResponse p0, android.accounts.Account p1, int p2, int p3) { throw DefHit.deny("AccountManagerService.copyAccountToUser", "android.permission.COPY_ACCOUNTS"); }
    @Override public void onAccountAccessed(java.lang.String p0) { /* 本物と同じ答え */ }
    @Override public void updateAppPermission(android.accounts.Account p0, java.lang.String p1, int p2, boolean p3) { throw DefHit.deny("AccountManagerService.updateAppPermission", "@system"); }
}
