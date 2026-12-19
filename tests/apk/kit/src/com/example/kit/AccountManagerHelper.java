package com.example.kit;
import android.content.Context;
class AccountManagerHelper { static int count(Context c) { return android.accounts.AccountManager.get(c).getAccounts().length; } }
