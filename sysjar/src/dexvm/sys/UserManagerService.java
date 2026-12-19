package dexvm.sys;

import android.content.pm.UserInfo;
import android.content.pm.UserProperties;
import android.os.Bundle;
import android.os.IUserManager;
import android.os.UserManager;
import java.util.ArrayList;
import java.util.List;

/** 本物の UserManagerService の代わり。ユーザーは 0 番（持ち主・管理者）1 人だけで、いつも鍵が開いている */
public abstract class UserManagerService extends UserManagerServiceDefaults {
    static final long START = android.os.SystemClock.elapsedRealtime();

    static UserInfo owner() {
        UserInfo u = new UserInfo(0, "Owner", null,
                UserInfo.FLAG_PRIMARY | UserInfo.FLAG_ADMIN | UserInfo.FLAG_FULL | UserInfo.FLAG_SYSTEM | UserInfo.FLAG_MAIN | UserInfo.FLAG_INITIALIZED,
                UserManager.USER_TYPE_FULL_SYSTEM);
        u.serialNumber = 0;
        return u;
    }

    @Override public UserInfo getUserInfo(int id) { return id == 0 ? owner() : null; }
    @Override public UserInfo getPrimaryUser() { return owner(); }
    @Override public int getMainUserId() { return 0; }
    @Override public List<UserInfo> getUsers(boolean excludeDying) { List<UserInfo> l = new ArrayList<>(); l.add(owner()); return l; }
    @Override public int[] getProfileIds(int id, boolean enabledOnly) { return new int[] { id }; }
    @Override public int[] getProfileIdsExcludingHidden(int id, boolean enabledOnly) { return new int[] { id }; }
    @Override public UserInfo getProfileParent(int id) { return null; }
    @Override public int getProfileParentId(int id) { return id; }
    @Override public int getCredentialOwnerProfile(int id) { return id; }
    @Override public String getProfileType(int id) { return ""; }
    @Override public UserProperties getUserPropertiesCopy(int id) { return new UserProperties.Builder().build(); }
    @Override public boolean isUserUnlocked(int id) { return id == 0; }
    @Override public boolean isUserUnlockingOrUnlocked(int id) { return id == 0; }
    @Override public boolean isUserRunning(int id) { return id == 0; }
    @Override public boolean isUserForeground(int id) { return id == 0; }
    @Override public boolean isUserVisible(int id) { return id == 0; }
    @Override public boolean isUserOfType(int id, String type) { return id == 0 && UserManager.USER_TYPE_FULL_SYSTEM.equals(type); }
    @Override public boolean isHeadlessSystemUserMode() { return false; }
    @Override public boolean isQuietModeEnabled(int id) { return false; }
    @Override public boolean isDemoUser(int id) { return false; }
    @Override public boolean isRestricted(int id) { return false; }
    @Override public int getUserRestrictionSource(String key, int id) { return 0; }
    @Override public int getUserSerialNumber(int id) { return id == 0 ? 0 : -1; }
    @Override public int getUserHandle(int serial) { return serial == 0 ? 0 : -1; }
    @Override public long getUserCreationTime(int id) { return 0; }
    @Override public long getUserStartRealtime() { return START; }
    @Override public long getUserUnlockRealtime() { return START; }
    @Override public int getUserSwitchability(int id) { return 0; }
    @Override public boolean canAddMoreUsersOfType(String type) { return false; }
    @Override public boolean canAddMoreProfilesToUser(String type, int id, boolean allowedToRemoveOne) { return false; }

    // ---- step49: よく使われる残り（ユーザーは 0 番の持ち主 1 人だけ。ほかのユーザーは作れない） ----
    @Override public String getUserName() { return "Owner"; }
    @Override public boolean isUserNameSet(int id) { return false; }
    @Override public boolean isAdminUser(int id) { return id == 0; }
    @Override public boolean isForegroundUserAdmin() { return true; }
    @Override public boolean isMainUser(int id) { return id == 0; }
    @Override public boolean isPreCreated(int id) { return false; }
    @Override public boolean isSameProfileGroup(int a, int b) { return a == b; }
    @Override public boolean hasBadge(int id) { return false; }
    @Override public boolean hasBaseUserRestriction(String key, int id) { return false; }
    @Override public boolean hasRestrictedProfiles(int id) { return false; }
    @Override public boolean canHaveRestrictedProfile(int id) { return false; }
    @Override public boolean isSettingRestrictedForUser(String setting, int userId, String value, int callingUid) { return false; }
    @Override public boolean isUserSwitcherEnabled(boolean showEvenIfNotActionable, int id) { return false; }
    @Override public boolean isUserTypeSupportedIncludingSystem(String type) { return UserManager.USER_TYPE_FULL_SYSTEM.equals(type); }
    @Override public boolean someUserHasAccount(String name, String type) { return false; }
    @Override public boolean someUserHasSeedAccount(String name, String type) { return false; }
    @Override public boolean removeUser(int id) { return false; }
    @Override public boolean removeUserEvenWhenDisallowed(int id) { return false; }
    @Override public int removeUserWhenPossible(int id, boolean overrideDevicePolicy) { return -3; }   // REMOVE_RESULT_ERROR_USER_NOT_FOUND 相当（消せる人はいない）
    @Override public boolean markGuestForDeletion(int id) { return false; }
    @Override public boolean setUserEphemeral(int id, boolean e) { return false; }
    @Override public boolean requestQuietModeEnabled(String pkg, boolean enable, int id, android.content.IntentSender target, int flags) { return false; }
    @Override public Bundle getApplicationRestrictions(String pkg) { return new Bundle(); }
    @Override public Bundle getApplicationRestrictionsForUser(String pkg, int id) { return new Bundle(); }
    @Override public Bundle getDefaultGuestRestrictions() { return new Bundle(); }
    @Override public int getBootUser() { return 0; }
    @Override public int getCommunalProfileId() { return -10000; }   // USER_NULL
    @Override public int getPreviousUserToEnterForeground() { return -10000; }
    @Override public int getMainDisplayIdAssignedToUser(int id) { return 0; }
    @Override public int getCurrentAllowedNumberOfUsers(String type) { return 1; }
    @Override public int getRemainingCreatableUserCount(String type) { return 0; }
    @Override public int getRemainingCreatableProfileCount(String type, int id) { return 0; }
    @Override public int[] getVisibleUsers() { return new int[] { 0 }; }
    @Override public List<UserInfo> getProfiles(int id, boolean enabledOnly) {
        List<UserInfo> l = new ArrayList<>(); if (id == 0) l.add(owner()); return l;
    }
    @Override public List<UserInfo> getGuestUsers() { return new ArrayList<>(); }
    @Override public String getUserAccount(int id) { return null; }
    @Override public String getSeedAccountName(int id) { return null; }
    @Override public String getSeedAccountType(int id) { return null; }
    @Override public android.os.PersistableBundle getSeedAccountOptions(int id) { return null; }
    @Override public int getUserRemovability(int id) { return 1; }    // 持ち主は消せない
    @Override public int getUserLogoutability(int id) { return 1; }

    // --- step53: 利用者の制限（「アプリを入れられない」など）を覚えておく。覚えるだけで、何かを止めることはしない
    private final android.os.Bundle restrictions53 = new android.os.Bundle();
    @Override public void setUserRestriction(String key, boolean value, int userId) {
        synchronized (restrictions53) { if (value) restrictions53.putBoolean(key, true); else restrictions53.remove(key); }
    }
    @Override public android.os.Bundle getUserRestrictions(int id) { synchronized (restrictions53) { return new android.os.Bundle(restrictions53); } }
    @Override public boolean hasUserRestriction(String key, int id) { synchronized (restrictions53) { return restrictions53.getBoolean(key, false); } }
    @Override public boolean hasUserRestrictionOnAnyUser(String key) { return hasUserRestriction(key, 0); }
}
