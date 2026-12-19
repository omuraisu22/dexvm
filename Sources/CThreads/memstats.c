// memstats.c — wasm の malloc の使い方を数える（Package.swift の dexwasm に --wrap=malloc など）。
// iPad でページがメモリ不足で止められた時、どこに使っているかを知るため。
#include <stdint.h>
#include <stddef.h>
#include "cthreads.h"

#if defined(__wasm__)
#include <malloc.h>
static int64_t live, count, peak;
static int64_t bucket[32];

// 1MB 以上の塊は、どれが生きているかを覚える（大きさで何かがわかる: フォント・dex・APK など）
#define BIGN 256
static void *bigp[BIGN]; static int64_t bigs[BIGN];
static int biglock;
static void bigadd(void *p, size_t n) {
  while (__atomic_exchange_n(&biglock, 1, __ATOMIC_ACQUIRE)) {}
  for (int i = 0; i < BIGN; i++) if (!bigp[i]) { bigp[i] = p; bigs[i] = (int64_t)n; break; }
  __atomic_store_n(&biglock, 0, __ATOMIC_RELEASE);
}
static void bigdel(void *p) {
  while (__atomic_exchange_n(&biglock, 1, __ATOMIC_ACQUIRE)) {}
  for (int i = 0; i < BIGN; i++) if (bigp[i] == p) { bigp[i] = 0; bigs[i] = 0; break; }
  __atomic_store_n(&biglock, 0, __ATOMIC_RELEASE);
}
int dexvm_malloc_big(int64_t *out, int max) {
  int k = 0;
  while (__atomic_exchange_n(&biglock, 1, __ATOMIC_ACQUIRE)) {}
  for (int i = 0; i < BIGN && k < max; i++) if (bigp[i]) out[k++] = bigs[i];
  __atomic_store_n(&biglock, 0, __ATOMIC_RELEASE);
  return k;
}
int dexvm_malloc_bigp(uintptr_t *ptrs, int64_t *out, int max) {
  int k = 0;
  while (__atomic_exchange_n(&biglock, 1, __ATOMIC_ACQUIRE)) {}
  for (int i = 0; i < BIGN && k < max; i++) if (bigp[i]) { ptrs[k] = (uintptr_t)bigp[i]; out[k++] = bigs[i]; }
  __atomic_store_n(&biglock, 0, __ATOMIC_RELEASE);
  return k;
}
// 256B〜1MB の塊を 4 個に 1 個、覚えておく（場所で決まる箱に上書き。消えたら空ける）。
// あとで中身の先頭（Swift の物なら型の印）を見て、何の塊が多いかを調べる
#define SAMP 65536
static uintptr_t sptr[SAMP]; static int32_t ssize[SAMP];
static uint32_t sctr;
static inline uint32_t sh(void *p) { uintptr_t x = (uintptr_t)p >> 3; x ^= x >> 15; x *= 0x2c1b3c6dU; x ^= x >> 12; return (uint32_t)x & (SAMP - 1); }
static void sampadd(void *p, size_t n) {
  if (n < 256 || n >= (1 << 20)) return;
  if ((__atomic_add_fetch(&sctr, 1, __ATOMIC_RELAXED) & 3) != 0) return;
  uint32_t h = sh(p);
  __atomic_store_n(&ssize[h], (int32_t)n, __ATOMIC_RELAXED);
  __atomic_store_n(&sptr[h], (uintptr_t)p, __ATOMIC_RELAXED);
}
static void sampdel(void *p, size_t n) {
  if (n < 256 || n >= (1 << 20)) return;
  uintptr_t e = (uintptr_t)p;
  __atomic_compare_exchange_n(&sptr[sh(p)], &e, 0, 0, __ATOMIC_RELAXED, __ATOMIC_RELAXED);
}
int dexvm_malloc_samples(uintptr_t *ptrs, int64_t *sizes, int max, int64_t lo, int64_t hi) {
  int k = 0;
  for (int i = 0; i < SAMP && k < max; i++) {
    uintptr_t p = __atomic_load_n(&sptr[i], __ATOMIC_RELAXED);
    int64_t n = __atomic_load_n(&ssize[i], __ATOMIC_RELAXED);
    if (p && n >= lo && n < hi) { ptrs[k] = p; sizes[k] = n; k++; }
  }
  return k;
}
static int bk(size_t n) { int b = 0; while (n > 1 && b < 31) { n >>= 1; b++; } return b; }
static void add(void *p) {
  if (!p) return;
  size_t n = malloc_usable_size(p);
  int64_t v = __atomic_add_fetch(&live, (int64_t)n, __ATOMIC_RELAXED);
  __atomic_add_fetch(&count, 1, __ATOMIC_RELAXED);
  __atomic_add_fetch(&bucket[bk(n)], (int64_t)n, __ATOMIC_RELAXED);
  if (n >= (1 << 20)) bigadd(p, n);
  sampadd(p, n);
  int64_t pk = __atomic_load_n(&peak, __ATOMIC_RELAXED);
  while (v > pk && !__atomic_compare_exchange_n(&peak, &pk, v, 1, __ATOMIC_RELAXED, __ATOMIC_RELAXED)) {}
}
static void sub(void *p) {
  if (!p) return;
  size_t n = malloc_usable_size(p);
  __atomic_sub_fetch(&live, (int64_t)n, __ATOMIC_RELAXED);
  __atomic_sub_fetch(&count, 1, __ATOMIC_RELAXED);
  __atomic_sub_fetch(&bucket[bk(n)], (int64_t)n, __ATOMIC_RELAXED);
  if (n >= (1 << 20)) bigdel(p);
  sampdel(p, n);
}
void *__real_malloc(size_t);
void __real_free(void *);
void *__real_calloc(size_t, size_t);
void *__real_realloc(void *, size_t);
void *__real_aligned_alloc(size_t, size_t);
int __real_posix_memalign(void **, size_t, size_t);
void *__wrap_malloc(size_t n) { void *p = __real_malloc(n); add(p); return p; }
void __wrap_free(void *p) { sub(p); __real_free(p); }
void *__wrap_calloc(size_t a, size_t b) { void *p = __real_calloc(a, b); add(p); return p; }
void *__wrap_realloc(void *o, size_t n) {
  size_t on = o ? malloc_usable_size(o) : 0;
  void *p = __real_realloc(o, n);
  if (p || n == 0) { if (o) { __atomic_sub_fetch(&live, (int64_t)on, __ATOMIC_RELAXED); __atomic_sub_fetch(&count, 1, __ATOMIC_RELAXED); __atomic_sub_fetch(&bucket[bk(on)], (int64_t)on, __ATOMIC_RELAXED); if (on >= (1 << 20)) bigdel(o); sampdel(o, on); } add(p); }
  return p;
}
void *__wrap_aligned_alloc(size_t a, size_t n) { void *p = __real_aligned_alloc(a, n); add(p); return p; }
int __wrap_posix_memalign(void **r, size_t a, size_t n) { int e = __real_posix_memalign(r, a, n); if (e == 0) add(*r); return e; }

void dexvm_malloc_stats(int64_t *out) {
  out[0] = __atomic_load_n(&live, __ATOMIC_RELAXED);
  out[1] = __atomic_load_n(&count, __ATOMIC_RELAXED);
  out[2] = __atomic_load_n(&peak, __ATOMIC_RELAXED);
  out[3] = (int64_t)__builtin_wasm_memory_size(0) * 65536;
  for (int i = 0; i < 32; i++) out[4 + i] = __atomic_load_n(&bucket[i], __ATOMIC_RELAXED);
}
#else
void dexvm_malloc_stats(int64_t *out) { for (int i = 0; i < 36; i++) out[i] = 0; }
int dexvm_malloc_big(int64_t *out, int max) { (void)out; (void)max; return 0; }
int dexvm_malloc_bigp(uintptr_t *ptrs, int64_t *out, int max) { (void)ptrs; (void)out; (void)max; return 0; }
int dexvm_malloc_samples(uintptr_t *ptrs, int64_t *sizes, int max, int64_t lo, int64_t hi) { (void)ptrs; (void)sizes; (void)max; (void)lo; (void)hi; return 0; }
#endif
