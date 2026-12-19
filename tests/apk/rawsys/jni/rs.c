// rawsys: svc 命令で直接システムを呼ぶ（libc を通さない）＋ libc の syscall()
#include <stdint.h>
#include <stddef.h>
typedef void** JNIEnv; typedef void* jclass; typedef void* jstring;
#define FN(env, i, T) ((T)((*(env))[i]))
#define JNIEXPORT __attribute__((visibility("default")))
extern int snprintf(char*, size_t, const char*, ...);
extern long syscall(long, ...);
extern int pthread_create(unsigned long*, const void*, void* (*)(void*), void*); extern int pthread_join(unsigned long, void**);
extern int usleep(unsigned);
extern int* __errno(void);

static long sc(long n, long a, long b, long c, long d, long e, long f) {
  register long x8 __asm__("x8") = n; register long x0 __asm__("x0") = a; register long x1 __asm__("x1") = b;
  register long x2 __asm__("x2") = c; register long x3 __asm__("x3") = d; register long x4 __asm__("x4") = e; register long x5 __asm__("x5") = f;
  __asm__ volatile("svc #0" : "+r"(x0) : "r"(x8), "r"(x1), "r"(x2), "r"(x3), "r"(x4), "r"(x5) : "memory");
  return x0;
}
#define S0(n) sc(n,0,0,0,0,0,0)
#define S1(n,a) sc(n,(long)(a),0,0,0,0,0)
#define S2(n,a,b) sc(n,(long)(a),(long)(b),0,0,0,0)
#define S3(n,a,b,c) sc(n,(long)(a),(long)(b),(long)(c),0,0,0)
#define S4(n,a,b,c,d) sc(n,(long)(a),(long)(b),(long)(c),(long)(d),0,0)
#define S6(n,a,b,c,d,e,f) sc(n,(long)(a),(long)(b),(long)(c),(long)(d),(long)(e),(long)(f))

static char out[16384]; static int pos;
#define P(...) (pos += snprintf(out + pos, sizeof(out) - pos, __VA_ARGS__))

static volatile int fut; static int pfd[2]; static int efd;
static void* waker(void* a) {
  usleep(100000); fut = 1; S6(98, &fut, 1, 1, 0, 0, 0);          // FUTEX_WAKE
  usleep(50000); S3(64, pfd[1], "via-pipe", 8);
  unsigned long one = 1; usleep(50000); S3(64, efd, &one, 8);
  return 0;
}


static int srvfd; static long srvport; static char srvgot[16];
static void* srv(void* a) {
  int c = S3(202, srvfd, 0, 0);
  if (c >= 0) { S6(207, c, srvgot, 15, 0, 0, 0); S6(206, c, "pong", 4, 0, 0, 0); S1(57, c); }
  return 0;
}
static void part2(const char* dir) {
  char fp[256]; snprintf(fp, sizeof fp, "%s/p2.txt", dir);
  // timerfd: 30 ms 後と、その後 10 ms ごと
  int tf = S2(85, 1, 0);
  struct { long is, ins, vs, vns; } its = {0, 10000000, 0, 30000000};
  long st = S4(86, tf, 0, &its, 0);
  uint64_t exp = 0; long tr = S3(63, tf, &exp, 8);
  struct { int fd; short ev, rev; } pf = {tf, 1, 0};
  long pr = S4(73, &pf, 1, 0, 0);
  P("timerfd set %ld read %ld exp=%llu poll %ld rev %d\n", st, tr, (unsigned long long)exp, pr, pf.rev);
  its.vns = 0; its.ins = 0; S4(86, tf, 0, &its, 0);
  struct { long s, ns; } z = {0, 0}; pf.rev = 0;
  P("timerfd stopped poll %ld\n", S4(73, &pf, 1, &z, 0)); S1(57, tf);
  // inotify: ファイルを作ると知らせが来る
  int in = S1(26, 0);
  long wd = S3(27, in, dir, 0x100 | 0x2 | 0x200);
  int f = S4(56, -100, fp, 0x41 | 0x200, 0644); S3(64, f, "12345678", 8); S1(57, f);
  char ib[256]; long ir = S3(63, in, ib, sizeof ib);
  P("inotify wd %ld read %ld mask %x name '%s'\n", wd, ir, ir >= 16 ? *(uint32_t*)(ib + 4) : 0, ir > 16 ? ib + 16 : "");
  S1(57, in);
  // pselect6: 管
  int pp[2]; S2(59, pp, 0); S3(64, pp[1], "x", 1);
  uint64_t rs[16] = {0}; rs[pp[0] / 64] = 1ull << (pp[0] % 64); struct { long s, ns; } t1 = {0, 100000000};
  long ps = (pp[0] < 1024) ? S6(72, pp[0] + 1, rs, 0, 0, &t1, 0) : -999;
  P("pselect6 %ld bit %d\n", ps, (int)((rs[pp[0] / 64] >> (pp[0] % 64)) & 1));
  // tee・splice: 管 → 管 → ファイル
  int pq[2]; S2(59, pq, 0);
  long te = S4(77, pp[0], pq[1], 16, 0);
  int fo = S4(56, -100, fp, 0x2, 0);
  long off = 4; long sp = S6(76, pq[0], 0, fo, (long)&off, 16, 0);
  char rb[16] = {0}; S4(67, fo, rb, 15, 0);
  P("tee %ld splice %ld off %ld file '%s'\n", te, sp, off, rb);
  // preadv・pwritev・truncate・fallocate・copy_file_range
  char a1[3] = {0}, a2[4] = {0}; struct { void* b; long l; } iv[2] = {{a1, 2}, {a2, 3}};
  long pv = S4(69, fo, iv, 2, 1);
  struct { const void* b; long l; } wv[2] = {{"AB", 2}, {"CD", 2}};
  long pw = S4(70, fo, wv, 2, 0);
  long tr2 = S2(45, fp, 6);
  long fa = S4(47, fo, 0, 0, 20);
  unsigned char stx[256]; sc(291, -100, (long)fp, 0, 0x7ff, (long)stx, 0);
  char fp2[256]; snprintf(fp2, sizeof fp2, "%s/p2b.txt", dir);
  int f2 = S4(56, -100, fp2, 0x42 | 0x200, 0644);
  long o0 = 0; long cf = S6(285, fo, (long)&o0, f2, 0, 4, 0);
  char cb[8] = {0}; S4(67, f2, cb, 7, 0);
  P("preadv %ld '%s'+'%s' pwritev %ld truncate %ld fallocate %ld size %llu copy %ld '%s'\n", pv, a1, a2, pw, tr2, fa, *(unsigned long long*)(stx + 40), cf, cb);
  // close_range
  int k1 = S2(19, 0, 0), k2 = S2(19, 0, 0);
  long cr = S3(436, k1 < k2 ? k1 : k2, k1 < k2 ? k2 : k1, 0);
  P("close_range %ld then close %ld\n", cr, S1(57, k2));
  S1(57, f2); S1(57, fo);
  // 人・順番
  uint32_t ru[3]; long gr = S3(148, &ru[0], &ru[1], &ru[2]);
  uint32_t gs[8]; long gg = S2(158, 8, gs);
  P("getresuid %ld %u getgroups %ld first %u setuid0 %ld setsid %ld getsid %ld\n", gr, ru[0], gg, gg > 0 ? gs[0] : 0, S1(146, 0), S0(157), S1(156, 0));
  P("sched_getscheduler %ld setpriority 5 %ld getpriority %ld setpriority -5 %ld max FIFO %ld\n", S1(120, 0), S3(140, 0, 0, 5), S2(141, 0, 0), S3(140, 0, 0, -5), S1(125, 1));
  uint64_t tm[4]; P("times %s xattr %ld list %ld\n", S1(153, tm) > 0 ? "ok" : "ng", S4(8, fp, "user.a", 0, 0), S3(11, fp, 0, 0));
  // 断るもの
  P("mount %ld ptrace %ld setitimer %ld timer_create %ld io_uring %ld msgget %ld\n", S6(40, "a", "b", "c", 0, 0, 0), S4(117, 0, 1, 0, 0),
    ({ struct { long a, b, c, d; } it = {0, 0, 1, 0}; S3(103, 0, &it, 0); }), S3(107, 1, 0, 0), S2(425, 8, 0), S2(186, 0, 0));
  int sf = ({ uint64_t m = 1 << 9; S4(74, -1, &m, 8, 0x800); });
  char sbuf[128]; P("signalfd %d read %ld pidfd self %ld other %ld\n", sf, S3(63, sf, sbuf, 128), S2(434, S0(172), 0), S2(434, 1, 0));
  // ソケット: AF_UNIX の名前で
  struct { uint16_t fam; char path[108]; } ua = {1, {0}};
  snprintf(ua.path, sizeof ua.path, "%s/sock", dir);
  int us = S3(198, 1, 1, 0);
  long ub = S3(200, us, &ua, 2 + 60), ul = S2(201, us, 4);
  int uc = S3(198, 1, 1, 0);
  long ucn = S3(203, uc, &ua, 2 + 60);
  int ua2 = S3(202, us, 0, 0);
  long usn = S6(206, uc, "unix!", 5, 0, 0, 0);
  char ubuf[8] = {0}; long urc = S6(207, ua2, ubuf, 7, 0, 0, 0);
  P("unix socket %d bind %ld listen %ld connect %ld accept %d send %ld recv %ld '%s'\n", us, ub, ul, ucn, ua2, usn, urc, ubuf);
  S1(57, uc); S1(57, ua2); S1(57, us);
  // ソケット: 127.0.0.1 の TCP（VM の中だけ）
  struct { uint16_t fam; uint16_t port; uint32_t addr; char z[8]; } ia = {2, 0, 0x0100007f, {0}};
  srvfd = S3(198, 2, 1, 0);
  long ib2 = S3(200, srvfd, &ia, 16), il = S2(201, srvfd, 4);
  uint32_t alen = 16; S3(204, srvfd, &ia, &alen); srvport = (ia.port >> 8 | ia.port << 8) & 0xffff;
  unsigned long th; pthread_create(&th, 0, srv, 0);
  int cs = S3(198, 2, 1, 0);
  long icn = S3(203, cs, &ia, 16);
  long isn = S6(206, cs, "ping", 4, 0, 0, 0);
  char ibf[8] = {0}; long irc = S6(207, cs, ibf, 7, 0x100, 0, 0);
  int soerr = -1; uint32_t sl = 4; S6(209, cs, 1, 4, (long)&soerr, (long)&sl, 0);
  struct { uint16_t fam; uint16_t port; uint32_t addr; char z[8]; } pa; uint32_t pl = 16; long gp = S3(205, cs, &pa, &pl);
  pthread_join(th, 0);
  P("tcp bind %ld listen %ld port %ld connect %ld send %ld recv %ld '%s' srv got '%s' SO_ERROR %d peer %ld fam %d\n", ib2, il, srvport, icn, isn, irc, ibf, srvgot, soerr, gp, pa.fam);
  S1(57, cs); S1(57, srvfd);
  P("udp %ld\n", S3(198, 2, 2, 0));
}

JNIEXPORT jstring Java_com_example_rawsys_MainActivity_run(JNIEnv* e, jclass c, jstring jd) {
  pos = 0;
  const char* dir = FN(e, 169, const char* (*)(JNIEnv*, jstring, void*))(e, jd, 0);
  char fpath[256]; snprintf(fpath, sizeof fpath, "%s/rs.txt", dir);
  P("ids pid=%ld tid=%ld uid=%ld ppid=%ld libc.getpid=%ld\n", S0(172), S0(178), S0(174), S0(173), syscall(172));
  struct { char s[6][65]; } u; P("uname %ld %s %s %s\n", S1(160, &u), u.s[0], u.s[2], u.s[4]);
  long r = S3(56, -100, fpath, 0x41 | 0x200);   // O_WRONLY|O_CREAT|O_TRUNC
  P("openat %ld\n", r);
  if (r >= 0) { P("write %ld\n", S3(64, r, "raw-hello", 9)); S1(57, r); }
  r = S3(56, -100, fpath, 0);
  char buf[64] = {0}; P("read %ld '%s'\n", S3(63, r, buf, 63), buf);
  struct { uint64_t base, len; } iov[2]; char a[4] = {0}, b[8] = {0};
  S3(62, r, 0, 0); iov[0].base = (uint64_t)a; iov[0].len = 3; iov[1].base = (uint64_t)b; iov[1].len = 6;
  P("readv %ld '%s'+'%s'\n", S3(65, r, iov, 2), a, b);
  unsigned char st[256]; P("statx %ld size=%llu\n", sc(291, -100, (long)fpath, 0, 0x7ff, (long)st, 0), *(unsigned long long*)(st + 40));
  S1(57, r);
  int dfd = S3(56, -100, dir, 0x10000); char dents[512]; long dn = S3(61, dfd, dents, sizeof dents);
  int names = 0; for (long o = 0; o < dn; o += *(uint16_t*)(dents + o + 16)) names++;
  P("getdents64 %ld bytes, %d names\n", dn, names); S1(57, dfd);
  P("bad fd close %ld\n", S1(57, 9999));
  // pipe・eventfd・epoll・futex（もう 1 本のスレッドが起こす）
  P("pipe2 %ld\n", S2(59, pfd, 0)); efd = S2(19, 0, 0); P("eventfd %d\n", efd);
  int ep = S1(20, 0);
  struct { uint32_t ev; uint32_t pad; uint64_t data; } ee = {1, 0, 111}; S4(21, ep, 1, pfd[0], &ee);
  ee.data = 222; S4(21, ep, 1, efd, &ee);
  unsigned long th; pthread_create(&th, 0, waker, 0);
  long fw = S6(98, &fut, 0, 0, 0, 0, 0);                      // FUTEX_WAIT (値 0 の間)
  P("futex wait %ld fut=%d\n", fw, fut);
  struct { uint32_t ev; uint32_t pad; uint64_t data; } evs[4];
  long n1 = S6(22, ep, evs, 4, 2000, 0, 0); P("epoll 1: %ld data=%llu\n", n1, n1 > 0 ? (unsigned long long)evs[0].data : 0);
  char pb[16] = {0}; S3(63, pfd[0], pb, 15);
  long n2 = S6(22, ep, evs, 4, 2000, 0, 0); P("epoll 2: %ld data=%llu pipe='%s'\n", n2, n2 > 0 ? (unsigned long long)evs[0].data : 0, pb);
  unsigned long cnt = 0; P("eventfd read %ld value %lu\n", S3(63, efd, &cnt, 8), cnt);
  pthread_join(th, 0);
  P("futex timeout %ld\n", ({ struct { long s, ns; } ts = {0, 20000000}; S4(98, &fut, 0, 1, &ts); }));
  int sp[2]; P("socketpair %ld\n", S4(199, 1, 1, 0, sp)); S3(64, sp[0], "sp", 2); char sb[4] = {0}; S3(63, sp[1], sb, 3); P("  got '%s'\n", sb);
  // 名前・決まり
  uint64_t rl[2]; P("prlimit NOFILE %ld %llu/%llu\n", S4(261, 0, 7, 0, rl), (unsigned long long)rl[0], (unsigned long long)rl[1]);
  uint64_t mask = 0; P("affinity %ld mask=%llx\n", S3(123, 0, 8, &mask), (unsigned long long)mask);
  char si[112]; P("sysinfo %ld totalram=%llu\n", S1(179, si), *(unsigned long long*)(si + 32));
  char lk[128] = {0}; P("readlink exe %ld '%s'\n", S4(78, -100, "/proc/self/exe", lk, 127), lk);
  P("prctl get dumpable %ld\n", S2(167, 3, 0));
  // 断るもの
  P("clone(fork) %ld\n", S2(220, 17, 0));
  P("execve %ld\n", S3(221, "/system/bin/sh", 0, 0));
  P("wait4 %ld\n", S4(260, -1, 0, 0, 0));
  P("kill other %ld, self 0 %ld\n", S2(129, 1, 9), S2(129, S0(172), 0));
  P("clone3 %ld\n", S2(435, 0, 0));
  P("unknown 999 %ld\n", S0(999));
  long l = syscall(57, 9999); P("libc syscall close(9999) %ld errno=%d\n", l, *__errno());
  P("mmap %s\n", S6(222, 0, 8192, 3, 0x22, -1, 0) > 0 ? "ok" : "fail");
  part2(dir);
  return FN(e, 167, jstring (*)(JNIEnv*, const char*))(e, out);
}
