// cthreads.h — スレッドありの wasm（wasip1-threads）で、Swift から pthread を使うためのつなぎ
// （WASILibc のモジュールに pthread.h が入っていないので、ここで読む。Linux・Darwin でも害はない）
// スレッドなしの wasm（wasm32-unknown-wasi）には pthread.h が無い: そのときは時計などだけ
#if !defined(__wasi__) || defined(_REENTRANT) || defined(__wasm_atomics__)
#include <pthread.h>
#endif
#include <time.h>
#include <stdint.h>
/// JS（ページの Worker）と同じ場所を見る 32 ビットの数を、たして起こす（memory.atomic.notify）
static inline void dexvm_atomic_wake(volatile int32_t *p) {
  __atomic_fetch_add(p, 1, __ATOMIC_SEQ_CST);
#if defined(__wasm__) && defined(__wasm_atomics__)
  __builtin_wasm_memory_atomic_notify((int32_t *)p, 0xffffffffu);
#endif
}
/// JS（ページ）が足す 32 ビットの数を読む（ほかの Worker が書くので、毎回メモリから読む）
static inline int32_t dexvm_atomic_load(volatile int32_t *p) { return __atomic_load_n(p, __ATOMIC_SEQ_CST); }
/// 今の時刻（CLOCK_REALTIME は WASI ではマクロの形なので Swift から見えない）
static inline int dexvm_now_realtime(struct timespec *ts) { return clock_gettime(CLOCK_REALTIME, ts); }
/// malloc の使い方（wasm だけ。リンカの --wrap で数える）。out[0] 使用中のバイト・[1] 個数・[2] 最大の使用中・
/// [3] wasm のメモリの大きさ・[4〜35] 大きさの段ごとの使用中バイト（2 の何乗か）。数えていなければ 0
void dexvm_malloc_stats(int64_t *out);
/// 生きている 1MB 以上の塊の大きさ（最大 max 個）。数を返す
int dexvm_malloc_big(int64_t *out, int max);
/// 同じく、場所も（中身の先頭で何の塊かを見る）
int dexvm_malloc_bigp(uintptr_t *ptrs, int64_t *out, int max);
/// 覚えておいた 256B〜1MB の塊のうち、大きさが lo 以上 hi 未満のもの（場所と大きさ）。数を返す
int dexvm_malloc_samples(uintptr_t *ptrs, int64_t *sizes, int max, int64_t lo, int64_t hi);
