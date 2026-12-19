// nativetest の .so（NDK なしで clang --target=aarch64-linux-android で作る）
// JNI の関数表は番号で呼ぶ（jni.h の並び）
#include <stdint.h>
#include <stddef.h>
#include <stdarg.h>
typedef int32_t jint; typedef int64_t jlong; typedef double jdouble; typedef uint8_t jboolean; typedef int8_t jbyte;
typedef void* jobject; typedef jobject jclass, jstring, jarray, jthrowable, jobjectArray, jintArray, jbyteArray;
typedef void* jmethodID; typedef void* jfieldID;
typedef void** JNIEnv;   // *env = 関数の表
typedef void** JavaVM;
#define FN(env, i, T) ((T)((*(env))[i]))
#define JNIEXPORT __attribute__((visibility("default")))

extern int printf(const char*, ...); extern int snprintf(char*, size_t, const char*, ...);
extern void* malloc(size_t); extern void* realloc(void*, size_t); extern void free(void*);
extern size_t strlen(const char*); extern void* memset(void*, int, size_t); extern void* memcpy(void*, const void*, size_t);
extern int strcmp(const char*, const char*);
extern int __android_log_print(int, const char*, const char*, ...);
typedef unsigned long pthread_t;
extern int pthread_create(pthread_t*, const void*, void* (*)(void*), void*); extern int pthread_join(pthread_t, void**);
typedef struct { long v[5]; } pthread_mutex_t; typedef struct { long v[6]; } pthread_cond_t;
extern int pthread_mutex_lock(pthread_mutex_t*); extern int pthread_mutex_unlock(pthread_mutex_t*);
extern int pthread_cond_wait(pthread_cond_t*, pthread_mutex_t*); extern int pthread_cond_broadcast(pthread_cond_t*);
extern int usleep(unsigned);

static jclass findClass(JNIEnv* e, const char* n) { return FN(e, 6, jclass (*)(JNIEnv*, const char*))(e, n); }
static jstring newUTF(JNIEnv* e, const char* s) { return FN(e, 167, jstring (*)(JNIEnv*, const char*))(e, s); }
static const char* getUTF(JNIEnv* e, jstring s) { return FN(e, 169, const char* (*)(JNIEnv*, jstring, jboolean*))(e, s, 0); }
static void relUTF(JNIEnv* e, jstring s, const char* c) { FN(e, 170, void (*)(JNIEnv*, jstring, const char*))(e, s, c); }

static jint add(JNIEnv* e, jclass c, jint a, jint b) { return a + b; }

JNIEXPORT jint Java_com_example_nativetest_MainActivity_add(JNIEnv* e, jclass c, jint a, jint b) { return add(e, c, a, b); }

JNIEXPORT jstring Java_com_example_nativetest_MainActivity_concat(JNIEnv* e, jclass c, jstring a, jstring b) {
    const char* x = getUTF(e, a); const char* y = getUTF(e, b);
    size_t n = strlen(x) + strlen(y);
    char* buf = malloc(n + 1); memcpy(buf, x, strlen(x)); memcpy(buf + strlen(x), y, strlen(y) + 1);
    relUTF(e, a, x); relUTF(e, b, y);
    jstring r = newUTF(e, buf); free(buf); return r;
}
JNIEXPORT jint Java_com_example_nativetest_MainActivity_sumArray(JNIEnv* e, jclass c, jintArray a) {
    jint n = FN(e, 171, jint (*)(JNIEnv*, jarray))(e, a);
    jint* p = FN(e, 187, jint* (*)(JNIEnv*, jintArray, jboolean*))(e, a, 0);
    jint s = 0; for (int i = 0; i < n; i++) s += p[i];
    FN(e, 195, void (*)(JNIEnv*, jintArray, jint*, jint))(e, a, p, 2 /* JNI_ABORT */);
    return s;
}
JNIEXPORT void Java_com_example_nativetest_MainActivity_fillBytes(JNIEnv* e, jclass c, jbyteArray a, jint v) {
    jint n = FN(e, 171, jint (*)(JNIEnv*, jarray))(e, a);
    jbyte buf[16]; for (int i = 0; i < n && i < 16; i++) buf[i] = (jbyte)v;
    FN(e, 208, void (*)(JNIEnv*, jbyteArray, jint, jint, const jbyte*))(e, a, 0, n, buf);   // SetByteArrayRegion
}
JNIEXPORT jstring Java_com_example_nativetest_MainActivity_callBack(JNIEnv* e, jclass c, jstring who) {
    jmethodID m = FN(e, 113, jmethodID (*)(JNIEnv*, jclass, const char*, const char*))(e, c, "hello", "(Ljava/lang/String;)Ljava/lang/String;");
    return FN(e, 114, jobject (*)(JNIEnv*, jclass, jmethodID, ...))(e, c, m, who);     // CallStaticObjectMethod
}
JNIEXPORT jint Java_com_example_nativetest_MainActivity_bump(JNIEnv* e, jobject self, jint by) {
    jclass c = FN(e, 31, jclass (*)(JNIEnv*, jobject))(e, self);
    jfieldID f = FN(e, 94, jfieldID (*)(JNIEnv*, jclass, const char*, const char*))(e, c, "counter", "I");
    jint v = FN(e, 100, jint (*)(JNIEnv*, jobject, jfieldID))(e, self, f);               // GetIntField
    FN(e, 109, void (*)(JNIEnv*, jobject, jfieldID, jint))(e, self, f, v + by);          // SetIntField
    return v;
}
JNIEXPORT jint Java_com_example_nativetest_MainActivity_callTwice(JNIEnv* e, jobject self, jint x) {
    jclass c = FN(e, 31, jclass (*)(JNIEnv*, jobject))(e, self);
    jmethodID m = FN(e, 33, jmethodID (*)(JNIEnv*, jclass, const char*, const char*))(e, c, "twice", "(I)I");
    return FN(e, 49, jint (*)(JNIEnv*, jobject, jmethodID, ...))(e, self, m, x);         // CallIntMethod
}
JNIEXPORT void Java_com_example_nativetest_MainActivity_throwIt(JNIEnv* e, jclass c, jstring msg) {
    const char* s = getUTF(e, msg);
    FN(e, 14, jint (*)(JNIEnv*, jclass, const char*))(e, findClass(e, "java/lang/IllegalStateException"), s);
    relUTF(e, msg, s);
}
static jlong fibr(int n) { return n < 2 ? n : fibr(n - 1) + fibr(n - 2); }
JNIEXPORT jlong Java_com_example_nativetest_MainActivity_fib(JNIEnv* e, jclass c, jint n) { return fibr(n); }
JNIEXPORT jlong Java_com_example_nativetest_MainActivity_bench(JNIEnv* e, jclass c, jint n) { return fibr(n); }
JNIEXPORT jdouble Java_com_example_nativetest_MainActivity_harmonic(JNIEnv* e, jclass c, jint n) {
    double d = 0; for (int i = 1; i <= n; i++) d += 1.0 / i; return d;
}
JNIEXPORT jstring Java_com_example_nativetest_MainActivity_sprintfTest(JNIEnv* e, jclass c, jint i, jdouble d, jstring s) {
    char buf[128]; const char* x = getUTF(e, s);
    snprintf(buf, sizeof buf, "[%d|%5.2f|%s|%x|%08lld]", i, d, x, 255, (long long)123);
    relUTF(e, s, x);
    __android_log_print(4, "NT", "sprintf %s", buf);
    return newUTF(e, buf);
}
JNIEXPORT jint Java_com_example_nativetest_MainActivity_directSum(JNIEnv* e, jclass c, jobject bb) {
    uint8_t* p = FN(e, 230, void* (*)(JNIEnv*, jobject))(e, bb);
    jlong n = FN(e, 231, jlong (*)(JNIEnv*, jobject))(e, bb);
    if (!p) return -1;
    jint s = 0; for (int i = 0; i < n; i++) s += p[i]; return s;
}
JNIEXPORT jobjectArray Java_com_example_nativetest_MainActivity_makeStrings(JNIEnv* e, jclass c, jint n) {
    jobjectArray a = FN(e, 172, jobjectArray (*)(JNIEnv*, jint, jclass, jobject))(e, n, findClass(e, "java/lang/String"), 0);
    for (int i = 0; i < n; i++) {
        char b[16]; snprintf(b, sizeof b, "s%d", i);
        FN(e, 174, void (*)(JNIEnv*, jobjectArray, jint, jobject))(e, a, i, newUTF(e, b));
    }
    return a;
}
JNIEXPORT jstring Java_com_example_nativetest_MainActivity_mallocTest(JNIEnv* e, jclass c, jint n) {
    void* ps[64]; long total = 0;
    for (int i = 0; i < 64; i++) { ps[i] = malloc(n + i * 37); memset(ps[i], i, n + i * 37); total += n + i * 37; }
    for (int i = 0; i < 64; i += 2) { ps[i] = realloc(ps[i], (n + i * 37) * 2); }
    int ok = 1; for (int i = 0; i < 64; i++) if (((unsigned char*)ps[i])[n - 1] != i) ok = 0;
    for (int i = 0; i < 64; i++) free(ps[i]);
    char b[64]; snprintf(b, sizeof b, "%s total=%ld", ok ? "ok" : "BAD", total);
    return newUTF(e, b);
}
static int shared[8];
static void* worker(void* arg) { long i = (long)arg; shared[i] = (int)(i * 10 + 1); return (void*)(i + 100); }
static pthread_mutex_t mu; static pthread_cond_t cv; static volatile long counter, ready;
static void* adder(void* arg) {
    pthread_mutex_lock(&mu); while (!ready) pthread_cond_wait(&cv, &mu); pthread_mutex_unlock(&mu);
    for (int i = 0; i < 20000; i++) { pthread_mutex_lock(&mu); long c = counter; if ((i & 1023) == 0) usleep(100); counter = c + 1; pthread_mutex_unlock(&mu); }
    return 0;
}
/* 4 本が鍵を取り合って数を足す（cond で一斉に始める）。正しければ 80000 */
JNIEXPORT jint Java_com_example_nativetest_MainActivity_lockTest(JNIEnv* e, jclass c) {
    pthread_t t[4]; counter = 0; ready = 0;
    for (long i = 0; i < 4; i++) if (pthread_create(&t[i], 0, adder, 0) != 0) return -1;
    usleep(2000);
    pthread_mutex_lock(&mu); ready = 1; pthread_cond_broadcast(&cv); pthread_mutex_unlock(&mu);
    for (int i = 0; i < 4; i++) pthread_join(t[i], 0);
    return (jint)counter;
}
JNIEXPORT jint Java_com_example_nativetest_MainActivity_threadTest(JNIEnv* e, jclass c, jint n) {
    pthread_t t[8]; int sum = 0;
    for (long i = 0; i < n; i++) if (pthread_create(&t[i], 0, worker, (void*)i) != 0) return -1;
    for (int i = 0; i < n; i++) { void* r; pthread_join(t[i], &r); sum += (int)(long)r + shared[i]; }
    return sum;
}
static jint regd(JNIEnv* e, jclass c, jint x) { return x * 100 + 7; }

typedef struct { const char* name; const char* sig; void* fn; } JNINativeMethod;
JNIEXPORT jint JNI_OnLoad(JavaVM* vm, void* reserved) {
    JNIEnv* e = 0;
    if (FN(vm, 6, jint (*)(JavaVM*, void**, jint))(vm, (void**)&e, 0x00010006) != 0) return -1;   // GetEnv
    jclass c = findClass(e, "com/example/nativetest/MainActivity");
    JNINativeMethod ms[] = { { "registered", "(I)I", (void*)regd } };
    if (FN(e, 215, jint (*)(JNIEnv*, jclass, const JNINativeMethod*, jint))(e, c, ms, 1) != 0) return -1;
    jfieldID f = FN(e, 144, jfieldID (*)(JNIEnv*, jclass, const char*, const char*))(e, c, "onloadSeen", "I");
    FN(e, 154 + 5, void (*)(JNIEnv*, jclass, jfieldID, jint))(e, c, f, 77);                       // SetStaticIntField
    return 0x00010006;
}

// JIT の確かめ: いろいろな命令を回して、まとめた数を返す（PC の解釈と同じになれば正しい）
static uint64_t mixbuf[64];
static unsigned char bbuf[256];
__attribute__((noinline)) static uint64_t mixstep(uint64_t h, uint64_t i) {
    int32_t a = (int32_t)(h ^ i), b = (int32_t)(i * 7 + 3);
    uint32_t ua = (uint32_t)a, ub = (uint32_t)b | 1;
    h += (uint64_t)(a / (b | 1)) + (ua % ub) + (uint64_t)((int64_t)h >> 13) + (h << 7) + (h >> 51);
    h ^= (uint64_t)(((unsigned __int128)h * 0x9E3779B97F4A7C15ull) >> 64);
    h += (uint64_t)(((__int128)(int64_t)h * -12345678901ll) >> 64);
    h += __builtin_clzll(h | 1) + __builtin_ctzll(h | 0x8000) + (uint64_t)__builtin_popcountll(h);
    h += (a < b) ? 11 : 13; h += (ua < ub) ? 17 : 19; h += ((int64_t)h < 0) ? 23 : 29;
    h += ((h >> 9) & 0x3ff) | ((h & 0xff) << 20);
    int64_t s = (int64_t)(int16_t)h + (int64_t)(int8_t)(h >> 8) + (int64_t)(int32_t)(h >> 16);
    h += (uint64_t)s;
    mixbuf[i & 63] ^= h; h += mixbuf[(i * 5) & 63];
    bbuf[i & 255] = (unsigned char)h; h += bbuf[(i * 3) & 255] + *(uint16_t*)(bbuf + ((i * 2) & 254));
    double d = (double)(int64_t)(h & 0xfffff) * 0.5 + 1.25;
    float f = (float)(h & 0xffff) / 3.0f;
    h += (uint64_t)(int64_t)(d * d - (double)f) + (d > 1000.0 ? 1 : 2) + (uint64_t)(uint32_t)(int32_t)(f * -2.0f);
    h = (h << 3) | (h >> 61);
    return h;
}
JNIEXPORT jlong Java_com_example_nativetest_MainActivity_mix(JNIEnv* e, jclass c, jint n) {
    uint64_t h = 0x1234567;
    for (int k = 0; k < 64; k++) mixbuf[k] = k * 0x1111;
    for (int k = 0; k < 256; k++) bbuf[k] = (unsigned char)k;
    for (int i = 0; i < n; i++) h = mixstep(h, (uint64_t)i);
    return (jlong)h;
}
// 配列を何度もなめる（読み書きの速さ）
JNIEXPORT jlong Java_com_example_nativetest_MainActivity_loopBench(JNIEnv* e, jclass c, jint n) {
    int* a = (int*)malloc(4096 * sizeof(int));
    for (int i = 0; i < 4096; i++) a[i] = i * 3;
    jlong s = 0;
    for (int r = 0; r < n; r++) for (int i = 0; i < 4096; i++) { a[i] = a[i] * 5 + r; s += a[(i * 7) & 4095]; }
    free(a);
    return s;
}
