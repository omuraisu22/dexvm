package dexvm.sys;

import android.os.IBinder;
import android.os.ResultReceiver;
import android.view.inputmethod.CursorAnchorInfo;
import android.view.inputmethod.EditorInfo;
import android.view.inputmethod.InputMethodInfo;
import android.view.inputmethod.InputMethodSubtype;
import com.android.internal.inputmethod.IInputMethodClient;
import com.android.internal.inputmethod.IRemoteAccessibilityInputConnection;
import com.android.internal.inputmethod.IRemoteComputerControlInputConnection;
import com.android.internal.inputmethod.IRemoteInputConnection;
import com.android.internal.inputmethod.InputMethodInfoSafeList;
import com.android.internal.inputmethod.InputMethodSubtypeSafeList;
import com.android.internal.view.IInputMethodManager;
import java.util.ArrayList;

/**
 * 本物の InputMethodManagerService の代わり。キーボード（IME）のアプリは無く、文字はページ（iPad のキーボード）から入る。
 * ここでは「IME は 1 つも無い」と答え、文字の口は dexvm.sys.Ime（ページのキーボード）に渡す。
 */
public abstract class InputMethodManagerService extends InputMethodManagerServiceDefaults {
    @Override public void addClient(IInputMethodClient c, IRemoteInputConnection ic, int displayId) { }
    @Override public InputMethodInfoSafeList getInputMethodList(int userId, int directBootAwareness) { return InputMethodInfoSafeList.create(new ArrayList<InputMethodInfo>()); }
    @Override public InputMethodInfoSafeList getEnabledInputMethodList(int userId) { return InputMethodInfoSafeList.create(new ArrayList<InputMethodInfo>()); }
    @Override public InputMethodSubtypeSafeList getEnabledInputMethodSubtypeList(String imiId, boolean allowsImplicit, int userId) {
        return InputMethodSubtypeSafeList.create(new ArrayList<InputMethodSubtype>());
    }
    @Override public InputMethodInfo getCurrentInputMethodInfoAsUser(int userId) { return null; }
    @Override public InputMethodSubtype getCurrentInputMethodSubtype(int userId) { return null; }
    @Override public InputMethodSubtype getLastInputMethodSubtype(int userId) { return null; }
    @Override public void startInputOrWindowGainedFocus(int reason, IInputMethodClient client, IBinder windowToken, int startInputFlags, int softInputMode,
            int windowFlags, EditorInfo editorInfo, IRemoteInputConnection ic, IRemoteAccessibilityInputConnection aic,
            IRemoteComputerControlInputConnection ccic, int targetSdk, int userId, ResultReceiver imeBackCallbackReceiver,
            boolean imeRequestedVisible, int startInputSeq) {
        Ime.start(ic, editorInfo);
    }
    @Override public int getInputMethodWindowVisibleHeight(IInputMethodClient c) { return 0; }
    @Override public void reportPerceptible(IBinder token, boolean perceptible) { }
    @Override public void removeImeSurfaceFromWindow(IBinder token) { }
    @Override public boolean isImeTraceEnabled() { return false; }
    @Override public boolean isStylusHandwritingAvailableAsUser(int userId, boolean connectionless) { return false; }
    @Override public void showInputMethodPickerFromClient(IInputMethodClient c, int mode) { }
    @Override public void setAdditionalInputMethodSubtypes(String id, InputMethodSubtype[] s, int userId) { }
    @Override public void setExplicitlyEnabledInputMethodSubtypes(String id, int[] h, int userId) { }
    @Override public void startStylusHandwriting(IInputMethodClient c) { }
    @Override public void prepareStylusHandwritingDelegation(IInputMethodClient c, int userId, String a, String b) { }
    @Override public boolean acceptStylusHandwritingDelegation(IInputMethodClient c, int userId, String a, String b, int f) { return false; }
    @Override public void startConnectionlessStylusHandwriting(IInputMethodClient c, int userId, CursorAnchorInfo i, String a, String b,
            com.android.internal.inputmethod.IConnectionlessHandwritingCallback cb) { }
    @Override public com.android.internal.inputmethod.IImeTracker getImeTrackerService() { return null; }
    // --- step56k: ペンで書く引き継ぎ（同期の方と同じ答え）
    @Override public void acceptStylusHandwritingDelegationAsync(IInputMethodClient c, int userId, String delegatePkg, String delegatorPkg, int flags,
            com.android.internal.inputmethod.IBooleanListener cb) {
        boolean r = acceptStylusHandwritingDelegation(c, userId, delegatePkg, delegatorPkg, flags);
        if (cb != null) try { cb.onResult(r); } catch (Exception e) { }
    }
}
