package dexvm.sys;

import android.accounts.Account;
import android.accounts.IAccountManagerResponse;
import android.accounts.AuthenticatorDescription;
import android.accounts.IAccountManager;

/** 本物の AccountManagerService（"account"）の代わり。アカウントは 1 つも無い */
public abstract class AccountManagerService extends AccountManagerServiceDefaults {
    @Override public Account[] getAccountsAsUser(String type, int userId, String opPackageName) { return new Account[0]; }
    @Override public Account[] getAccountsForPackage(String pkg, int uid, String opPackageName) { return new Account[0]; }
    @Override public Account[] getAccountsByTypeForPackage(String type, String pkg, String opPackageName) { return new Account[0]; }
    @Override public AuthenticatorDescription[] getAuthenticatorTypes(int userId) { return new AuthenticatorDescription[0]; }

    // アカウントは作れない（無い）ので、聞かれても「無い」と答える
    @Override public boolean addAccountExplicitly(Account a, String pw, android.os.Bundle extras, String pkg) { return false; }
    @Override public boolean addAccountExplicitlyWithVisibility(Account a, String pw, android.os.Bundle extras, java.util.Map v, String pkg) { return false; }
    @Override public boolean removeAccountExplicitly(Account a) { return false; }
    @Override public boolean accountAuthenticated(Account a) { return false; }
    @Override public String getPassword(Account a) { return null; }
    @Override public String getUserData(Account a, String key) { return null; }
    @Override public String peekAuthToken(Account a, String type) { return null; }
    @Override public String getPreviousName(Account a) { return null; }
    @Override public boolean someUserHasAccount(Account a) { return false; }
    @Override public boolean hasAccountAccess(Account a, String pkg, android.os.UserHandle u) { return false; }
    @Override public int getAccountVisibility(Account a, String pkg) { return 0; }
    @Override public boolean setAccountVisibility(Account a, String pkg, int v) { return false; }
    @Override public java.util.Map getPackagesAndVisibilityForAccount(Account a) { return new java.util.HashMap(); }
    @Override public java.util.Map getAccountsAndVisibilityForPackage(String pkg, String type) { return new java.util.HashMap(); }
    @Override public android.content.IntentSender createRequestAccountAccessIntentSenderAsUser(Account a, String pkg, android.os.UserHandle u) { return null; }

    // --- step53: 返事を待たせる問いには、すぐ返事をする（返事が無いと、アプリの AccountManagerFuture.getResult がずっと待ってしまう）。
    // アカウントの種類（認証の係）は 1 つも無いので、本物の Android でその種類の係が無い時と同じく「できない」と答える
    private static void err(IAccountManagerResponse r, String what) {
        if (r == null) return;
        try { r.onError(android.accounts.AccountManager.ERROR_CODE_UNSUPPORTED_OPERATION, "この種類のアカウントを扱う係がありません: " + what); } catch (Exception e) { }
    }
    private static void ok(IAccountManagerResponse r, android.os.Bundle b) {
        if (r == null) return;
        try { r.onResult(b); } catch (Exception e) { }
    }
    @Override public void addAccount(IAccountManagerResponse r, String type, String tokenType, String[] features, boolean expectActivity, android.os.Bundle opts) { err(r, type); }
    @Override public void addAccountAsUser(IAccountManagerResponse r, String type, String tokenType, String[] features, boolean expectActivity, android.os.Bundle opts, int userId) { err(r, type); }
    @Override public void startAddAccountSession(IAccountManagerResponse r, String type, String tokenType, String[] features, boolean expectActivity, android.os.Bundle opts) { err(r, type); }
    @Override public void editProperties(IAccountManagerResponse r, String type, boolean expectActivity) { err(r, type); }
    @Override public void getAuthTokenLabel(IAccountManagerResponse r, String type, String tokenType) { err(r, type); }
    @Override public void confirmCredentialsAsUser(IAccountManagerResponse r, Account a, android.os.Bundle opts, boolean expectActivity, int userId) { err(r, a == null ? null : a.type); }
    @Override public void updateCredentials(IAccountManagerResponse r, Account a, String tokenType, boolean expectActivity, android.os.Bundle opts) { err(r, a == null ? null : a.type); }
    @Override public void startUpdateCredentialsSession(IAccountManagerResponse r, Account a, String tokenType, boolean expectActivity, android.os.Bundle opts) { err(r, a == null ? null : a.type); }
    @Override public void finishSessionAsUser(IAccountManagerResponse r, android.os.Bundle session, boolean expectActivity, android.os.Bundle appInfo, int userId) { err(r, "session"); }
    @Override public void isCredentialsUpdateSuggested(IAccountManagerResponse r, Account a, String status) { err(r, a == null ? null : a.type); }
    @Override public void hasFeatures(IAccountManagerResponse r, Account a, String[] features, int userId, String opPackageName) { err(r, a == null ? null : a.type); }
    @Override public void getAuthToken(IAccountManagerResponse r, Account a, String tokenType, boolean notifyOnAuthFailure, boolean expectActivity, android.os.Bundle opts) { err(r, a == null ? null : a.type); }
    @Override public void renameAccount(IAccountManagerResponse r, Account a, String newName) { err(r, a == null ? null : a.type); }
    // アカウントは無いので、消す物も無い（false）
    @Override public void removeAccountAsUser(IAccountManagerResponse r, Account a, boolean expectActivity, int userId) {
        android.os.Bundle b = new android.os.Bundle(); b.putBoolean(android.accounts.AccountManager.KEY_BOOLEAN_RESULT, false); ok(r, b);
    }
    // 探しても見つからない（空の一覧・空の答え）
    @Override public void getAccountsByFeatures(IAccountManagerResponse r, String type, String[] features, String opPackageName) {
        android.os.Bundle b = new android.os.Bundle(); b.putParcelableArray(android.accounts.AccountManager.KEY_ACCOUNTS, new Account[0]); ok(r, b);
    }
    @Override public void getAccountByTypeAndFeatures(IAccountManagerResponse r, String type, String[] features, String opPackageName) { ok(r, new android.os.Bundle()); }
    @Override public void invalidateAuthToken(String type, String token) {}
    @Override public void registerAccountListener(String[] types, String opPackageName) {}
    @Override public void unregisterAccountListener(String[] types, String opPackageName) {}

    // --- step56j: 秘密の書き換え。本物は「その種類のアカウントを扱う係（認証の係）がこのアプリか」を確かめて、違えば SecurityException。
    // DexVM には認証の係が 1 つも無いので、どの種類でも本物と同じく断る
    private static SecurityException notMine(Account a, String what) {
        if (a == null) throw new IllegalArgumentException("account cannot be null");
        int uid = android.os.Binder.getCallingUid();
        DefHit.once("AccountManagerService." + what, "アカウントの秘密を書き換えようとしたので断った（" + what + "。DexVM にはアカウントの係がありません）");
        return new SecurityException("uid " + uid + " cannot " + what + " for accounts of type: " + a.type);
    }
    @Override public void setPassword(Account a, String pw) { throw notMine(a, "set secrets"); }
    @Override public void clearPassword(Account a) { throw notMine(a, "clear passwords"); }
    @Override public void setUserData(Account a, String key, String value) { throw notMine(a, "set user data"); }
    @Override public void setAuthToken(Account a, String type, String token) { throw notMine(a, "set auth tokens"); }
}
