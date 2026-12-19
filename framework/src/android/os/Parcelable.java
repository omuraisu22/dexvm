package android.os;

/** 型合わせ用。DexVM では Bundle に入れるとき、そのまま（写さずに）持つ */
public interface Parcelable {
    int PARCELABLE_WRITE_RETURN_VALUE = 1, CONTENTS_FILE_DESCRIPTOR = 1;
    int describeContents();
    void writeToParcel(Parcel dest, int flags);
    interface Creator<T> { T createFromParcel(Parcel source); T[] newArray(int size); }
    interface ClassLoaderCreator<T> extends Creator<T> { T createFromParcel(Parcel source, ClassLoader loader); }
}
