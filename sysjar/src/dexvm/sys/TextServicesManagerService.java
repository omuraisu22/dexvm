package dexvm.sys;

import com.android.internal.textservice.ITextServicesManager;

/** 本物の TextServicesManagerService の代わり（つづりの確認の係。確認の仕組みは入っていないので「切」） */
public abstract class TextServicesManagerService extends TextServicesManagerServiceDefaults {
    @Override public android.view.textservice.SpellCheckerSubtype getCurrentSpellCheckerSubtype(int userId, boolean allowImplicitlySelectedSubtype) { return null; }

    @Override public boolean isSpellCheckerEnabled(int userId) { return false; }
    @Override public android.view.textservice.SpellCheckerInfo[] getEnabledSpellCheckers(int userId) { return new android.view.textservice.SpellCheckerInfo[0]; }

    // --- step53: スペルチェックの係（アプリ）は入っていないので無し（本物でも入っていなければ null）
    @Override public android.view.textservice.SpellCheckerInfo getCurrentSpellChecker(int userId, String locale) { return null; }
}
