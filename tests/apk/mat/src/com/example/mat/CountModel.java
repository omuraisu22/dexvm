package com.example.mat;

import androidx.lifecycle.MutableLiveData;
import androidx.lifecycle.ViewModel;

/** 画面をまたいで覚える数（ViewModel・LiveData の試験） */
public class CountModel extends ViewModel {
    public final MutableLiveData<Integer> items = new MutableLiveData<>(20);
}
