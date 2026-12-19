#include <arm_neon.h>
#include <stdint.h>
int printf(const char*, ...);
#define NOVEC _Pragma("clang loop vectorize(disable) interleave(disable) unroll(disable)")
static uint8_t A8[256], B8[256], O8[256], R8[256];
static int16_t A16[128], B16[128], O16[128], R16[128];
static int32_t A32[64], B32[64], O32[64], R32[64];
static float AF[64], BF[64], OF[64], RF[64];
static uint32_t seed = 12345;
static uint32_t rnd(void) { seed = seed * 1103515245u + 12345u; return seed >> 7; }
static void init(void) {
  NOVEC for (int i = 0; i < 256; i++) { A8[i] = rnd(); B8[i] = rnd(); }
  NOVEC for (int i = 0; i < 128; i++) { A16[i] = rnd(); B16[i] = rnd(); }
  NOVEC for (int i = 0; i < 64; i++) { A32[i] = rnd(); B32[i] = rnd(); AF[i] = (int)(rnd() % 2000) / 7.0f - 100; BF[i] = (int)(rnd() % 2000) / 13.0f + 1; }
}
static int fails = 0, ntest = 0, quiet = 0;
static void chk(const char *n, const void *a, const void *b, int len) {
  const uint8_t *x = a, *y = b; ntest++;
  NOVEC for (int i = 0; i < len; i++) if (x[i] != y[i]) { if (!quiet) printf("NEON FAIL %s at byte %d: %d vs %d\n", n, i, x[i], y[i]); fails++; return; }
}
static uint8_t sat8(int v) { return v < 0 ? 0 : v > 255 ? 255 : v; }
static int16_t sat16(int v) { return v < -32768 ? -32768 : v > 32767 ? 32767 : v; }
static int8_t sats8(int v) { return v < -128 ? -128 : v > 127 ? 127 : v; }
static uint64_t acc;
#define FOLD(p, n) do { const uint8_t *q = (const uint8_t*)(p); NOVEC for (int k = 0; k < (n); k++) acc = acc * 31 + q[k]; } while (0)

__attribute__((visibility("default"))) long neon_main(void) {
  init();
  // 1. u8 add / sub / qadd / qsub / hadd / rhadd / abd / min / max / mul
  for (int i = 0; i < 256; i += 16) {
    uint8x16_t a = vld1q_u8(A8 + i), b = vld1q_u8(B8 + i);
    vst1q_u8(O8 + i, veorq_u8(vaddq_u8(a, b), vqaddq_u8(a, b)));
  }
  NOVEC for (int i = 0; i < 256; i++) R8[i] = (uint8_t)(A8[i] + B8[i]) ^ sat8(A8[i] + B8[i]);
  chk("add/qadd u8", O8, R8, 256);
  for (int i = 0; i < 256; i += 16) {
    uint8x16_t a = vld1q_u8(A8 + i), b = vld1q_u8(B8 + i);
    vst1q_u8(O8 + i, vaddq_u8(vaddq_u8(vqsubq_u8(a, b), vrhaddq_u8(a, b)), vaddq_u8(vhaddq_u8(a, b), vabdq_u8(a, b))));
  }
  NOVEC for (int i = 0; i < 256; i++) { int a = A8[i], b = B8[i]; R8[i] = sat8(a - b) + ((a + b + 1) >> 1) + ((a + b) >> 1) + (a > b ? a - b : b - a); }
  chk("qsub/rhadd/hadd/abd u8", O8, R8, 256);
  for (int i = 0; i < 256; i += 16) {
    uint8x16_t a = vld1q_u8(A8 + i), b = vld1q_u8(B8 + i);
    vst1q_u8(O8 + i, vaddq_u8(vmulq_u8(vminq_u8(a, b), vmaxq_u8(a, b)), vcntq_u8(a)));
  }
  NOVEC for (int i = 0; i < 256; i++) { int a = A8[i], b = B8[i]; R8[i] = (uint8_t)((a < b ? a : b) * (a > b ? a : b)) + __builtin_popcount(a); }
  chk("min/max/mul/cnt u8", O8, R8, 256);
  // 2. compare / bsl / tst
  for (int i = 0; i < 256; i += 16) {
    uint8x16_t a = vld1q_u8(A8 + i), b = vld1q_u8(B8 + i);
    uint8x16_t m = vcgtq_u8(a, b);
    vst1q_u8(O8 + i, veorq_u8(vbslq_u8(m, a, b), vtstq_u8(a, b)));
  }
  NOVEC for (int i = 0; i < 256; i++) { int a = A8[i], b = B8[i]; R8[i] = (a > b ? a : b) ^ ((a & b) ? 255 : 0); }
  chk("cgt/bsl/tst u8", O8, R8, 256);
  for (int i = 0; i < 256; i += 16) {
    int8x16_t a = vreinterpretq_s8_u8(vld1q_u8(A8 + i)), b = vreinterpretq_s8_u8(vld1q_u8(B8 + i));
    uint8x16_t m = vorrq_u8(vcgeq_s8(a, b), vceqzq_s8(a));
    vst1q_u8(O8 + i, vaddq_u8(m, vreinterpretq_u8_s8(vqabsq_s8(vqsubq_s8(a, b)))));
  }
  NOVEC for (int i = 0; i < 256; i++) { int a = (int8_t)A8[i], b = (int8_t)B8[i]; int m = (a >= b || a == 0) ? 255 : 0; int d = sats8(a - b); d = d < 0 ? (d == -128 ? 127 : -d) : d; R8[i] = (uint8_t)(m + d); }
  chk("s8 cge/ceqz/qsub/qabs", O8, R8, 256);
  // 3. widening / narrowing
  for (int i = 0; i < 128; i += 8) {
    uint8x8_t a = vld1_u8(A8 + i), b = vld1_u8(B8 + i);
    uint16x8_t w = vmlal_u8(vaddl_u8(a, b), a, b);
    vst1q_s16(O16 + i, vreinterpretq_s16_u16(vsubw_u8(w, b)));
  }
  NOVEC for (int i = 0; i < 128; i++) R16[i] = (int16_t)(uint16_t)(A8[i] + B8[i] + A8[i] * B8[i] - B8[i]);
  chk("addl/mlal/subw u8", O16, R16, 256);
  for (int i = 0; i < 128; i += 8) {
    int16x8_t a = vld1q_s16(A16 + i), b = vld1q_s16(B16 + i);
    uint8x8_t n1 = vqmovun_s16(a); int8x8_t n2 = vqmovn_s16(b); uint8x8_t n3 = vmovn_u16(vreinterpretq_u16_s16(a));
    uint8x8_t n4 = vqrshrun_n_s16(b, 4); uint8x8_t n5 = vshrn_n_u16(vreinterpretq_u16_s16(a), 3);
    uint8x8_t r = vadd_u8(vadd_u8(n1, vreinterpret_u8_s8(n2)), vadd_u8(n3, vadd_u8(n4, n5)));
    vst1_u8(O8 + i, r);
  }
  NOVEC for (int i = 0; i < 128; i++) { int a = A16[i], b = B16[i];
    R8[i] = (uint8_t)(sat8(a) + (uint8_t)sats8(b) + (uint8_t)a + sat8((b + 8) >> 4) + (uint8_t)((uint16_t)a >> 3)); }
  chk("qmovun/qmovn/movn/qrshrun/shrn", O8, R8, 128);
  for (int i = 0; i < 128; i += 8) {
    int16x8_t a = vld1q_s16(A16 + i), b = vld1q_s16(B16 + i);
    int32x4_t lo = vmull_s16(vget_low_s16(a), vget_low_s16(b)), hi = vmull_high_s16(a, b);
    int16x8_t r = vcombine_s16(vqrshrn_n_s32(lo, 12), vqrshrn_n_s32(hi, 12));
    r = vaddq_s16(r, vqdmulhq_s16(a, b)); r = vaddq_s16(r, vqrdmulhq_s16(a, b));
    vst1q_s16(O16 + i, r);
  }
  NOVEC for (int i = 0; i < 128; i++) { long long p = (long long)A16[i] * B16[i];
    int v1 = sat16((int)((p + 2048) >> 12)); int v2 = sat16((int)((2 * p) >> 16)); int v3 = sat16((int)((2 * p + 32768) >> 16));
    R16[i] = (int16_t)(v1 + v2 + v3); }
  chk("mull/qrshrn/qdmulh/qrdmulh s16", O16, R16, 256);
  // 4. shifts
  for (int i = 0; i < 128; i += 8) {
    int16x8_t a = vld1q_s16(A16 + i), b = vld1q_s16(B16 + i);
    int16x8_t s = vandq_s16(b, vdupq_n_s16(15));
    int16x8_t r = vaddq_s16(vshlq_n_s16(a, 3), vshrq_n_s16(a, 5));
    r = vaddq_s16(r, vrshrq_n_s16(a, 4)); r = vsraq_n_s16(r, a, 2);
    r = vaddq_s16(r, vshlq_s16(a, vnegq_s16(s))); r = vaddq_s16(r, vqshlq_n_s16(a, 2));
    r = vaddq_s16(r, vreinterpretq_s16_u16(vshrq_n_u16(vreinterpretq_u16_s16(a), 7)));
    vst1q_s16(O16 + i, r);
  }
  NOVEC for (int i = 0; i < 128; i++) { int a = A16[i], s = B16[i] & 15;
    int r = (int16_t)(a << 3) + (a >> 5); r = (int16_t)(r + ((a + 8) >> 4)); r = (int16_t)(r + (a >> 2));
    r = (int16_t)(r + (a >> s)); r = (int16_t)(r + sat16(a * 4)); r = (int16_t)(r + ((uint16_t)a >> 7)); R16[i] = r; }
  chk("shl/shr/rshr/sra/sshl/qshl/ushr s16", O16, R16, 256);
  // 5. i32 mla / abs / neg / min / clz / rev
  for (int i = 0; i < 64; i += 4) {
    int32x4_t a = vld1q_s32(A32 + i), b = vld1q_s32(B32 + i);
    int32x4_t r = vmlaq_s32(vabsq_s32(a), a, b); r = vmlsq_n_s32(r, b, 3);
    r = vaddq_s32(r, vminq_s32(a, b)); r = vaddq_s32(r, vreinterpretq_s32_u32(vclzq_u32(vreinterpretq_u32_s32(a))));
    r = veorq_s32(r, vreinterpretq_s32_u8(vrev32q_u8(vreinterpretq_u8_s32(b))));
    vst1q_s32(O32 + i, r);
  }
  NOVEC for (int i = 0; i < 64; i++) { unsigned a = A32[i], b = B32[i];
    unsigned r = ((int)a < 0 ? -a : a) + a * b - b * 3 + ((int)a < (int)b ? a : b) + (a ? __builtin_clz(a) : 32);
    r ^= __builtin_bswap32(b); R32[i] = r; }
  chk("s32 mla/mls/abs/min/clz/rev32", O32, R32, 256);
  // 6. reductions
  { uint32_t s = 0; int32_t mx = 0;
    for (int i = 0; i < 256; i += 16) { uint8x16_t a = vld1q_u8(A8 + i); s += vaddlvq_u8(a) + vmaxvq_u8(a) + vminvq_u8(a); }
    for (int i = 0; i < 64; i += 4) { int32x4_t a = vld1q_s32(A32 + i); s += vaddvq_s32(a); mx ^= vmaxvq_s32(a); }
    uint32_t t = 0; int32_t m2 = 0;
    NOVEC for (int i = 0; i < 256; i += 16) { int sum = 0, mx8 = 0, mn8 = 255; NOVEC for (int k = 0; k < 16; k++) { sum += A8[i+k]; if (A8[i+k] > mx8) mx8 = A8[i+k]; if (A8[i+k] < mn8) mn8 = A8[i+k]; } t += sum + mx8 + mn8; }
    NOVEC for (int i = 0; i < 64; i += 4) { int sum = 0, m = A32[i]; NOVEC for (int k = 0; k < 4; k++) { sum += A32[i+k]; if (A32[i+k] > m) m = A32[i+k]; } t += sum; m2 ^= m; }
    uint32_t o[2] = { s, (uint32_t)mx }, r[2] = { t, (uint32_t)m2 }; chk("reductions", o, r, 8); }
  { uint8_t o[16]; uint8x16_t a = vld1q_u8(A8); uint8x8_t p = vpadd_u8(vget_low_u8(a), vget_high_u8(a)); vst1_u8(o, p);
    uint16x8_t pl = vpaddlq_u8(a); vst1_u8(o + 8, vget_low_u8(vreinterpretq_u8_u16(pl)));
    uint8_t r[16]; NOVEC for (int k = 0; k < 8; k++) r[k] = A8[2*k] + A8[2*k+1];
    uint16_t r2[8]; NOVEC for (int k = 0; k < 8; k++) r2[k] = A8[2*k] + A8[2*k+1];
    NOVEC for (int k = 0; k < 8; k++) r[8 + k] = ((uint8_t*)r2)[k];
    chk("padd/paddl", o, r, 16); }
  // 7. permutes: zip / uzp / trn / ext / tbl / dup lane / rev64 / ld2-4 / st2-4
  for (int i = 0; i < 256; i += 32) {
    uint8x16_t a = vld1q_u8(A8 + i), b = vld1q_u8(A8 + i + 16);
    uint8x16x2_t z = vzipq_u8(a, b), u = vuzpq_u8(a, b), t = vtrnq_u8(a, b);
    uint8x16_t r = veorq_u8(z.val[0], u.val[1]); r = vaddq_u8(r, t.val[0]); r = veorq_u8(r, vextq_u8(a, b, 5));
    r = vaddq_u8(r, vqtbl1q_u8(a, vandq_u8(b, vdupq_n_u8(31)))); r = veorq_u8(r, vdupq_laneq_u8(b, 9));
    r = vaddq_u8(r, vrev64q_u8(a));
    vst1q_u8(O8 + i, r); vst1q_u8(O8 + i + 16, z.val[1]);
  }
  NOVEC for (int i = 0; i < 256; i += 32) { const uint8_t *a = A8 + i, *b = A8 + i + 16; NOVEC for (int k = 0; k < 16; k++) {
    int zl = (k & 1) ? b[k >> 1] : a[k >> 1]; int zh = (k & 1) ? b[8 + (k >> 1)] : a[8 + (k >> 1)];
    int u1 = k < 8 ? a[2*k+1] : b[2*(k-8)+1]; int t0 = (k & 1) ? b[k-1] : a[k];
    int ext = k + 5 < 16 ? a[k+5] : b[k+5-16]; int idx = b[k] & 31; int tb = idx < 16 ? a[idx] : 0;
    uint8_t r = zl ^ u1; r += t0; r ^= ext; r += tb; r ^= b[9]; r += a[(k & ~7) + 7 - (k & 7)];
    R8[i + k] = r; R8[i + 16 + k] = zh; } }
  chk("zip/uzp/trn/ext/tbl/dup/rev64", O8, R8, 256);
  { uint8_t o[96], r[96];
    uint8x16x3_t v3 = vld3q_u8(A8); vst1q_u8(o, vaddq_u8(v3.val[0], v3.val[2])); vst1q_u8(o + 16, v3.val[1]);
    uint8x16x4_t v4 = vld4q_u8(A8 + 64); vst1q_u8(o + 32, veorq_u8(v4.val[0], v4.val[3])); vst1q_u8(o + 48, vaddq_u8(v4.val[1], v4.val[2]));
    uint8x16x2_t v2 = vld2q_u8(A8 + 128); vst1q_u8(o + 64, vsubq_u8(v2.val[0], v2.val[1]));
    uint8x16x3_t w; w.val[0] = vld1q_u8(B8); w.val[1] = vld1q_u8(B8 + 16); w.val[2] = vld1q_u8(B8 + 32);
    uint8_t s3[48]; vst3q_u8(s3, w); uint8x16_t q = vld1q_u8(s3 + 16); vst1q_u8(o + 80, q);
    NOVEC for (int k = 0; k < 16; k++) { r[k] = A8[3*k] + A8[3*k+2]; r[16+k] = A8[3*k+1]; r[32+k] = A8[64+4*k] ^ A8[64+4*k+3];
      r[48+k] = A8[64+4*k+1] + A8[64+4*k+2]; r[64+k] = A8[128+2*k] - A8[128+2*k+1]; }
    NOVEC for (int k = 0; k < 16; k++) { int j = 16 + k; r[80+k] = B8[(j % 3) * 16 + j / 3]; }
    chk("ld2/ld3/ld4/st3", o, r, 96);
    uint8x8x4_t l4 = vld4_dup_u8(B8 + 7); uint8x16_t ldl = vld1q_lane_u8(B8 + 3, vdupq_n_u8(0), 5);
    uint8_t o2[16], r2[16]; vst1_u8(o2, vadd_u8(l4.val[0], l4.val[3])); vst1q_lane_u8(o2 + 8, ldl, 5);
    uint8x16x4_t t4; t4.val[0] = vld1q_u8(A8); t4.val[1] = vld1q_u8(A8+16); t4.val[2] = vld1q_u8(A8+32); t4.val[3] = vld1q_u8(A8+48);
    uint8x8_t tq = vqtbl4_u8(t4, vand_u8(vld1_u8(B8 + 50), vdup_n_u8(63)));
    uint8x16_t t1x = vqtbx1q_u8(vld1q_u8(B8), vld1q_u8(A8), vld1q_u8(B8 + 100));
    NOVEC for (int k = 0; k < 8; k++) r2[k] = B8[7] + B8[10]; r2[8] = B8[3];
    o2[9] = 0; r2[9] = 0; NOVEC for (int k = 10; k < 16; k++) { o2[k] = 0; r2[k] = 0; }
    chk("ld4r/ld1 lane/st1 lane", o2, r2, 16);
    uint8_t o3[24], r3[24]; vst1_u8(o3, tq); vst1q_u8(o3 + 8, t1x);
    NOVEC for (int k = 0; k < 8; k++) r3[k] = A8[B8[50 + k] & 63];
    NOVEC for (int k = 0; k < 16; k++) { int ix = B8[100 + k]; r3[8 + k] = ix < 16 ? A8[ix] : B8[k]; }
    chk("tbl4/tbx1", o3, r3, 24); }
  // 8. float
  for (int i = 0; i < 64; i += 4) {
    float32x4_t a = vld1q_f32(AF + i), b = vld1q_f32(BF + i);
    float32x4_t r = vfmaq_f32(vmulq_f32(a, b), a, vdupq_n_f32(0.5f));
    r = vaddq_f32(r, vdivq_f32(a, b)); r = vsubq_f32(r, vabsq_f32(a)); r = vaddq_f32(r, vmaxq_f32(a, b));
    r = vaddq_f32(r, vsqrtq_f32(b)); r = vaddq_f32(r, vrndnq_f32(vmulq_n_f32(a, 0.3f))); r = vaddq_f32(r, vminnmq_f32(a, b));
    r = vaddq_f32(r, vmulq_laneq_f32(a, b, 2)); r = vaddq_f32(r, vnegq_f32(vrndmq_f32(a)));
    vst1q_f32(OF + i, r);
  }
  NOVEC for (int i = 0; i < 64; i++) { float a = AF[i], b = BF[i];
    float r = __builtin_fmaf(a, 0.5f, a * b); r += a / b; r -= __builtin_fabsf(a); r += a > b ? a : b; r += __builtin_sqrtf(b);
    r += __builtin_roundevenf(a * 0.3f); r += a < b ? a : b; r += a * BF[(i & ~3) + 2]; r += -__builtin_floorf(a); RF[i] = r; }
  chk("f32 fma/div/abs/max/sqrt/rndn/minnm/lane/rndm", OF, RF, 256);
  for (int i = 0; i < 64; i += 4) {
    float32x4_t a = vld1q_f32(AF + i), b = vld1q_f32(BF + i);
    int32x4_t c = vcvtq_s32_f32(a); int32x4_t c2 = vcvtnq_s32_f32(vmulq_n_f32(b, 3.3f));
    uint32x4_t m = vcltq_f32(a, b); float32x4_t f = vcvtq_f32_s32(vaddq_s32(c, c2));
    int32x4_t r = vaddq_s32(vreinterpretq_s32_f32(vbslq_f32(m, f, a)), vreinterpretq_s32_u32(vcgeq_f32(a, vdupq_n_f32(0))));
    r = vaddq_s32(r, vcvtq_n_s32_f32(b, 4));
    vst1q_s32(O32 + i, r);
  }
  NOVEC for (int i = 0; i < 64; i++) { float a = AF[i], b = BF[i]; int c = (int)a; int c2 = (int)__builtin_roundevenf(b * 3.3f);
    float f = (float)(c + c2); float s = a < b ? f : a; int r; __builtin_memcpy(&r, &s, 4); r += a >= 0 ? -1 : 0; r += (int)(b * 16); R32[i] = r; }
  chk("f32 cvt/cvtn/clt/cge/scvtf/cvt_n", O32, R32, 256);
  { float s = 0, t = 0; for (int i = 0; i < 64; i += 4) { float32x4_t a = vld1q_f32(AF + i); s += vaddvq_f32(a) + vmaxvq_f32(a) + vpadds_f32(vget_low_f32(a)); }
    NOVEC for (int i = 0; i < 64; i += 4) { float x = (AF[i] + AF[i+1]) + (AF[i+2] + AF[i+3]); float m = AF[i]; NOVEC for (int k = 1; k < 4; k++) if (AF[i+k] > m) m = AF[i+k]; t += x + m + (AF[i] + AF[i+1]); }
    chk("f32 addv/maxv/padd", &s, &t, 4); }
  { double d[8], e[8]; float64x2_t a = vcvt_f64_f32(vld1_f32(AF)), b = vcvt_high_f64_f32(vld1q_f32(AF));
    float64x2_t r = vfmaq_f64(a, b, vdupq_n_f64(1.25)); vst1q_f64(d, r); vst1q_f64(d + 2, vsqrtq_f64(vabsq_f64(b)));
    float32x2_t n = vcvt_f32_f64(r); vst1_f32((float*)(d + 4), n); d[5] = 0; int64x2_t ci = vcvtq_s64_f64(vmulq_n_f64(b, 100)); vst1q_s64((int64_t*)(d + 6), ci);
    NOVEC for (int k = 0; k < 2; k++) { double x = AF[k], y = AF[2 + k]; e[k] = __builtin_fma(y, 1.25, x); e[2 + k] = __builtin_sqrt(__builtin_fabs(y)); }
    float nf[2] = { (float)e[0], (float)e[1] }; __builtin_memcpy(e + 4, nf, 8); e[5] = 0;
    int64_t ce[2] = { (int64_t)((double)AF[2] * 100), (int64_t)((double)AF[3] * 100) }; __builtin_memcpy(e + 6, ce, 16);
    chk("f64 cvt/fma/sqrt/cvtn/fcvtzs", d, e, 64); }
  // 9. i64 / mov / misc
  { int64_t o[8], r[8]; int64x2_t a = vld1q_s64((int64_t*)A32), b = vld1q_s64((int64_t*)B32);
    vst1q_s64(o, vaddq_s64(a, vshlq_n_s64(b, 3))); vst1q_s64(o + 2, vreinterpretq_s64_u64(vcgtq_s64(a, b)));
    vst1q_s64(o + 4, vsubq_s64(vshrq_n_s64(a, 9), vreinterpretq_s64_u64(vshrq_n_u64(vreinterpretq_u64_s64(b), 60))));
    uint64x2_t mm = vmull_u32(vld1_u32((uint32_t*)A32 + 8), vld1_u32((uint32_t*)B32 + 8)); vst1q_s64(o + 6, vreinterpretq_s64_u64(mm));
    int64_t *pa = (int64_t*)A32, *pb = (int64_t*)B32;
    NOVEC for (int k = 0; k < 2; k++) { r[k] = pa[k] + (int64_t)((uint64_t)pb[k] << 3); r[2+k] = pa[k] > pb[k] ? -1 : 0; r[4+k] = (pa[k] >> 9) - (int64_t)((uint64_t)pb[k] >> 60);
      r[6+k] = (int64_t)((uint64_t)(uint32_t)A32[8+k] * (uint32_t)B32[8+k]); }
    chk("i64 add/shl/cgt/sshr/ushr/umull", o, r, 64); }
  { uint8_t o[16], r[16]; uint8x16_t a = vld1q_u8(A8); a = vsetq_lane_u8(77, a, 3); uint16x8_t h = vreinterpretq_u16_u8(a);
    h = vsetq_lane_u16(vgetq_lane_u16(h, 7) + 1, h, 0); uint8x16_t m = vmvnq_u8(vreinterpretq_u8_u16(h)); m = vbicq_u8(m, vdupq_n_u8(0x81)); m = vornq_u8(m, vdupq_n_u8(0xfe));
    vst1q_u8(o, m);
    uint8_t t[16]; NOVEC for (int k = 0; k < 16; k++) t[k] = A8[k]; t[3] = 77; uint16_t h0 = (uint16_t)(t[14] | t[15] << 8) + 1; t[0] = h0; t[1] = h0 >> 8;
    NOVEC for (int k = 0; k < 16; k++) r[k] = ((uint8_t)~t[k] & ~0x81) | 0x01;
    chk("lane set/get/mvn/bic/orn", o, r, 16); }
  // 10. auto-vectorized loops (clang -O2)
  { static uint8_t img[3 * 256], gray[256]; static int32_t hist[64]; static float y[64];
    for (int i = 0; i < 768; i++) img[i] = (uint8_t)(i * 37 + 11);
    for (int i = 0; i < 256; i++) gray[i] = (uint8_t)((img[3*i] * 77 + img[3*i+1] * 150 + img[3*i+2] * 29) >> 8);
    uint8_t gr[256]; NOVEC for (int i = 0; i < 256; i++) gr[i] = (uint8_t)((img[3*i] * 77 + img[3*i+1] * 150 + img[3*i+2] * 29) >> 8);
    chk("auto rgb->gray", gray, gr, 256);
    for (int i = 0; i < 64; i++) hist[i] = A32[i] > 0 ? A32[i] / 3 : -A32[i] * 2;
    int32_t hr[64]; NOVEC for (int i = 0; i < 64; i++) hr[i] = A32[i] > 0 ? A32[i] / 3 : -A32[i] * 2;
    chk("auto select/div", hist, hr, 256);
    for (int i = 0; i < 64; i++) y[i] = AF[i] * 2.5f + BF[i] * BF[i];
    float yr[64]; NOVEC for (int i = 0; i < 64; i++) yr[i] = AF[i] * 2.5f + BF[i] * BF[i];
    chk("auto saxpy", y, yr, 256);
    uint32_t s = 0; for (int i = 0; i < 256; i++) s += A8[i] * B8[i];
    uint32_t sr = 0; NOVEC for (int i = 0; i < 256; i++) sr += A8[i] * B8[i];
    chk("auto dot u8", &s, &sr, 4);
    int64_t s64 = 0; for (int i = 0; i < 64; i++) s64 += (int64_t)A32[i] * B32[i];
    int64_t sr64 = 0; NOVEC for (int i = 0; i < 64; i++) sr64 += (int64_t)A32[i] * B32[i];
    chk("auto dot i64", &s64, &sr64, 8); }
  if (!quiet) printf("NEON %d/%d ok\n", ntest - fails, ntest);
  return fails;
}

__attribute__((visibility("default"))) long neon_bench(int n) {
  static uint8_t src[4096 * 3], dst[4096];
  for (int i = 0; i < 4096 * 3; i++) src[i] = (uint8_t)(i * 7);
  uint32_t acc2 = 0;
  for (int r = 0; r < n; r++) {
    for (int i = 0; i < 4096; i += 16) {
      uint8x16x3_t p = vld3q_u8(src + 3 * i);
      uint16x8_t lo = vmull_u8(vget_low_u8(p.val[0]), vdup_n_u8(77)); lo = vmlal_u8(lo, vget_low_u8(p.val[1]), vdup_n_u8(150)); lo = vmlal_u8(lo, vget_low_u8(p.val[2]), vdup_n_u8(29));
      uint16x8_t hi = vmull_high_u8(p.val[0], vdupq_n_u8(77)); hi = vmlal_high_u8(hi, p.val[1], vdupq_n_u8(150)); hi = vmlal_high_u8(hi, p.val[2], vdupq_n_u8(29));
      vst1q_u8(dst + i, vcombine_u8(vshrn_n_u16(lo, 8), vshrn_n_u16(hi, 8)));
    }
    acc2 += dst[r & 4095];
  }
  return acc2;
}

typedef void* JNIEnv_; typedef void* jclass_;
__attribute__((visibility("default"))) int Java_com_example_neontest_MainActivity_neonOnce(JNIEnv_ *e, jclass_ c) { fails = 0; ntest = 0; quiet = 0; return (int)neon_main(); }
// n 回まわす（JIT が入るように）。間違えた回数の合計
__attribute__((visibility("default"))) int Java_com_example_neontest_MainActivity_neonLoop(JNIEnv_ *e, jclass_ c, int n) {
  int bad = 0; quiet = 1;
  for (int k = 0; k < n; k++) { fails = 0; ntest = 0; bad += (int)neon_main(); }
  quiet = 0; return bad * 1000 + ntest;
}
__attribute__((visibility("default"))) long Java_com_example_neontest_MainActivity_neonBench(JNIEnv_ *e, jclass_ c, int n) { return neon_bench(n); }
