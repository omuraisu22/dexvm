package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（UserManagerService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class UserManagerServiceDefaults extends android.os.IUserManager.Stub {
    protected UserManagerServiceDefaults() { super(); }
    @Override public void addUserRestrictionsListener(android.os.IUserRestrictionsListener p0) { throw DefHit.denyMsg("UserManagerService.addUserRestrictionsListener", "Non-system caller"); }
    @Override public void clearSeedAccountData(int p0) { throw DefHit.deny("UserManagerService.clearSeedAccountData", "android.permission.MANAGE_USERS"); }
    @Override public android.content.pm.UserInfo createProfileForUserEvenWhenDisallowedWithThrow(java.lang.String p0, java.lang.String p1, int p2, int p3, java.lang.String[] p4) { throw DefHit.deny("UserManagerService.createProfileForUserEvenWhenDisallowedWithThrow", "android.permission.CREATE_USERS"); }
    @Override public android.content.pm.UserInfo createProfileForUserWithThrow(java.lang.String p0, java.lang.String p1, int p2, int p3, java.lang.String[] p4) { throw DefHit.deny("UserManagerService.createProfileForUserWithThrow", "android.permission.CREATE_USERS"); }
    @Override public android.content.pm.UserInfo createRestrictedProfileWithThrow(java.lang.String p0, int p1) { throw DefHit.deny("UserManagerService.createRestrictedProfileWithThrow", "android.permission.CREATE_USERS"); }
    @Override public android.os.UserHandle createUserWithAttributes(java.lang.String p0, java.lang.String p1, int p2, android.graphics.Bitmap p3, java.lang.String p4, java.lang.String p5, android.os.PersistableBundle p6) { throw DefHit.deny("UserManagerService.createUserWithAttributes", "android.permission.CREATE_USERS"); }
    @Override public android.content.pm.UserInfo createUserWithThrow(java.lang.String p0, java.lang.String p1, int p2) { throw DefHit.deny("UserManagerService.createUserWithThrow", "android.permission.CREATE_USERS"); }
    @Override public void evictCredentialEncryptionKey(int p0) { throw DefHit.deny("UserManagerService.evictCredentialEncryptionKey", "android.permission.MANAGE_USERS"); }
    @Override public java.lang.String[] getPreInstallableSystemPackages(java.lang.String p0) { throw DefHit.deny("UserManagerService.getPreInstallableSystemPackages", "android.permission.CREATE_USERS"); }
    @Override public int getProfileAccessibilityLabelResId(int p0) { /* 本物と同じ答え */ return (int) 0; }
    @Override public int getProfileLabelResId(int p0) { /* 本物と同じ答え */ return (int) 0; }
    @Override public int getUserBadgeColorResId(int p0) { /* 本物と同じ答え */ return (int) 0; }
    @Override public int getUserBadgeDarkColorResId(int p0) { /* 本物と同じ答え */ return (int) 0; }
    @Override public int getUserBadgeLabelResId(int p0) { /* 本物と同じ答え */ return (int) 0; }
    @Override public int getUserBadgeNoBackgroundResId(int p0) { /* 本物と同じ答え */ return (int) 0; }
    @Override public int getUserBadgeResId(int p0) { /* 本物と同じ答え */ return (int) 0; }
    @Override public android.os.ParcelFileDescriptor getUserIcon(int p0) { /* 本物と同じ答え */ return null; }
    @Override public int getUserIconBadgeResId(int p0) { /* 本物と同じ答え */ return (int) 0; }
    @Override public java.util.List<android.os.UserManager.EnforcingUser> getUserRestrictionSources(java.lang.String p0, int p1) { throw DefHit.deny("UserManagerService.getUserRestrictionSources", "android.permission.QUERY_USERS"); }
    @Override public int getUserStatusBarIconResId(int p0) { /* 本物と同じ答え */ return (int) 0; }
    @Override public android.content.pm.UserInfo preCreateUserWithThrow(java.lang.String p0) { throw DefHit.deny("UserManagerService.preCreateUserWithThrow", "android.permission.CREATE_USERS"); }
    @Override public void revokeUserAdmin(int p0) { throw DefHit.deny("UserManagerService.revokeUserAdmin", "android.permission.MANAGE_USERS"); }
    @Override public void setApplicationRestrictions(java.lang.String p0, android.os.Bundle p1, int p2) { throw DefHit.denyMsg("UserManagerService.setApplicationRestrictions", "Only system may: setApplicationRestrictions"); }
    @Override public void setBootUser(int p0) { throw DefHit.deny("UserManagerService.setBootUser", "android.permission.CREATE_USERS"); }
    @Override public void setDefaultGuestRestrictions(android.os.Bundle p0) { throw DefHit.deny("UserManagerService.setDefaultGuestRestrictions", "android.permission.MANAGE_USERS"); }
    @Override public void setSeedAccountData(int p0, java.lang.String p1, java.lang.String p2, android.os.PersistableBundle p3, boolean p4) { throw DefHit.deny("UserManagerService.setSeedAccountData", "android.permission.MANAGE_USERS"); }
    @Override public void setTemporaryActivitiesAllowlist(java.lang.String p0, java.util.List<android.content.ComponentName> p1) { throw DefHit.deny("UserManagerService.setTemporaryActivitiesAllowlist", "android.permission.MANAGE_USERS"); }
    @Override public void setUserAccount(int p0, java.lang.String p1) { throw DefHit.deny("UserManagerService.setUserAccount", "android.permission.MANAGE_USERS"); }
    @Override public void setUserAdmin(int p0) { throw DefHit.deny("UserManagerService.setUserAdmin", "android.permission.MANAGE_USERS"); }
    @Override public void setUserEnabled(int p0) { throw DefHit.deny("UserManagerService.setUserEnabled", "android.permission.MANAGE_USERS"); }
    @Override public void setUserIcon(int p0, android.graphics.Bitmap p1) { throw DefHit.deny("UserManagerService.setUserIcon", "android.permission.MANAGE_USERS"); }
    @Override public void setUserName(int p0, java.lang.String p1) { throw DefHit.deny("UserManagerService.setUserName", "android.permission.MANAGE_USERS"); }
}
