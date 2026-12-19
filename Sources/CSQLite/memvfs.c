// DexVM: SQLite のファイルをメモリに置く VFS（SQLITE_OS_OTHER なので、OS の部分をここで用意する）
// 中身はメモリに持つ。アプリのデータの場所のファイルは、書き終わり（コミット・閉じる）ごとに書いた所だけ iPad の側へも書く（hook）
#include "sqlite3.h"
#include <string.h>
#include <stdlib.h>
#include <stdio.h>

typedef struct MemData { char *name; unsigned char *buf; sqlite3_int64 size, cap; int refs, dead; struct MemData *next;
  /* iPad の側へも書く（persist）。前に書いてから変わった所（dlo..dhi）と、iPad の側の大きさ（-1 = まだ無い） */
  int persist; sqlite3_int64 dlo, dhi, hostSize;
  /* WAL の共有メモリ（本物は -shm ファイルを mmap。ここは 1 つのプロセスなのでメモリの塊）とそのロック */
  void **shm; int nShm; int shmShared[SQLITE_SHM_NLOCK]; void *shmExcl[SQLITE_SHM_NLOCK]; } MemData;
static MemData *files = 0;
static void flushAll(void);
typedef struct { sqlite3_file base; MemData *d; int delOnClose; unsigned heldShared, heldExcl; } MemFile;

typedef int (*dexvm_sqlite_hook_t)(int op, const char *name, const unsigned char *buf, sqlite3_int64 a, sqlite3_int64 b, unsigned char **out, sqlite3_int64 *outLen);
static dexvm_sqlite_hook_t hook = 0;
void dexvm_sqlite_set_hook(dexvm_sqlite_hook_t h) { hook = h; }
unsigned char *dexvm_sqlite_malloc(sqlite3_int64 n) { return malloc((size_t)(n > 0 ? n : 1)); }
static void flushData(MemData *d) {
  if (!hook || !d->persist || d->dead) return;
  int any = 0;
  if (d->dhi > d->dlo) {
    sqlite3_int64 hi = d->dhi < d->size ? d->dhi : d->size;
    if (hi > d->dlo) { hook(2, d->name, d->buf + d->dlo, d->dlo, hi - d->dlo, 0, 0); any = 1; }
  }
  if (d->size != d->hostSize) { hook(3, d->name, 0, d->size, 0, 0, 0); d->hostSize = d->size; any = 1; }
  if (any) hook(5, d->name, 0, 0, 0, 0, 0);
  d->dlo = 0x7fffffffffffffffLL; d->dhi = 0;
}
static void flushAll(void) { for (MemData *d = files; d; d = d->next) if (d->persist && (d->dhi > d->dlo || d->size != d->hostSize)) flushData(d); }
static MemData *findData(const char *n) { for (MemData *d = files; d; d = d->next) if (!d->dead && strcmp(d->name, n) == 0) return d; return 0; }
static void dropData(MemData *d) {
  MemData **p = &files;
  while (*p && *p != d) p = &(*p)->next;
  if (*p) *p = d->next;
  for (int i = 0; i < d->nShm; i++) free(d->shm[i]);
  free(d->shm); free(d->buf); free(d->name); free(d);
}

static int mClose(sqlite3_file *f) {
  MemFile *m = (MemFile*)f; MemData *d = m->d;
  if (d) {
    if (m->delOnClose) { d->dead = 1; if (hook && d->persist) hook(4, d->name, 0, 0, 0, 0, 0); }
    else flushData(d);
    d->refs--; if (d->dead && d->refs <= 0) dropData(d);
  }
  m->d = 0; return SQLITE_OK;
}
static int mRead(sqlite3_file *f, void *out, int n, sqlite3_int64 off) {
  MemData *d = ((MemFile*)f)->d;
  if (off >= d->size) { memset(out, 0, n); return SQLITE_IOERR_SHORT_READ; }
  sqlite3_int64 k = d->size - off; if (k > n) k = n;
  memcpy(out, d->buf + off, (size_t)k);
  if (k < n) { memset((char*)out + k, 0, (size_t)(n - k)); return SQLITE_IOERR_SHORT_READ; }
  return SQLITE_OK;
}
static int grow(MemData *d, sqlite3_int64 need) {
  if (need <= d->cap) return SQLITE_OK;
  sqlite3_int64 c = d->cap ? d->cap : 4096; while (c < need) c *= 2;
  unsigned char *b = realloc(d->buf, (size_t)c); if (!b) return SQLITE_IOERR_NOMEM;
  memset(b + d->cap, 0, (size_t)(c - d->cap)); d->buf = b; d->cap = c; return SQLITE_OK;
}
static int mWrite(sqlite3_file *f, const void *in, int n, sqlite3_int64 off) {
  MemData *d = ((MemFile*)f)->d;
  if (grow(d, off + n)) return SQLITE_IOERR_NOMEM;
  memcpy(d->buf + off, in, n); if (off + n > d->size) d->size = off + n;
  if (off < d->dlo) d->dlo = off; if (off + n > d->dhi) d->dhi = off + n;
  return SQLITE_OK;
}
static int mTruncate(sqlite3_file *f, sqlite3_int64 s) { MemData *d = ((MemFile*)f)->d; if (s < d->size) d->size = s; return SQLITE_OK; }
static int mSync(sqlite3_file *f, int fl) { flushData(((MemFile*)f)->d); return SQLITE_OK; }
static int mSize(sqlite3_file *f, sqlite3_int64 *s) { *s = ((MemFile*)f)->d->size; return SQLITE_OK; }
static int mLock(sqlite3_file *f, int l) { return SQLITE_OK; }
/* 書き終わり（ロックを SHARED 以下に下げる）: 変わった物を iPad の側へ */
static int mUnlock(sqlite3_file *f, int l) { if (l <= SQLITE_LOCK_SHARED) flushAll(); return SQLITE_OK; }
static int mCheck(sqlite3_file *f, int *r) { *r = 0; return SQLITE_OK; }
static int mCtrl(sqlite3_file *f, int op, void *a) { return SQLITE_NOTFOUND; }
static int mSector(sqlite3_file *f) { return 512; }
static int mDev(sqlite3_file *f) { return SQLITE_IOCAP_ATOMIC | SQLITE_IOCAP_SAFE_APPEND | SQLITE_IOCAP_SEQUENTIAL | SQLITE_IOCAP_POWERSAFE_OVERWRITE; }

/* WAL の共有メモリ: 本物の unixShmMap と同じく、szRegion バイトの塊を番号で返す（無ければ bExtend のときだけ作る） */
static int mShmMap(sqlite3_file *f, int iRegion, int szRegion, int bExtend, void volatile **pp) {
  MemData *d = ((MemFile*)f)->d;
  if (iRegion >= d->nShm) {
    if (!bExtend) { *pp = 0; return SQLITE_OK; }
    void **n = realloc(d->shm, sizeof(void*) * (iRegion + 1)); if (!n) return SQLITE_NOMEM;
    d->shm = n;
    for (int i = d->nShm; i <= iRegion; i++) { d->shm[i] = calloc(1, szRegion); if (!d->shm[i]) { d->nShm = i; return SQLITE_NOMEM; } }
    d->nShm = iRegion + 1;
  }
  *pp = d->shm[iRegion];
  return SQLITE_OK;
}
/* ロック: 同じプロセスの中の接続どうし（本物は fcntl のロック） */
static int mShmLock(sqlite3_file *f, int ofst, int n, int flags) {
  MemFile *m = (MemFile*)f; MemData *d = m->d;
  unsigned mask = ((1u << (ofst + n)) - 1) & ~((1u << ofst) - 1);
  if (flags & SQLITE_SHM_UNLOCK) {
    for (int i = ofst; i < ofst + n; i++) {
      if (m->heldExcl & (1u << i)) { d->shmExcl[i] = 0; }
      if (m->heldShared & (1u << i)) { d->shmShared[i]--; }
    }
    int hadExcl = (m->heldExcl & mask) != 0;
    m->heldExcl &= ~mask; m->heldShared &= ~mask;
    /* WAL の書き込み・チェックポイントが終わった: 変わった物を iPad の側へ */
    if (hadExcl) flushAll();
    return SQLITE_OK;
  }
  if (flags & SQLITE_SHM_SHARED) {
    for (int i = ofst; i < ofst + n; i++) if (d->shmExcl[i] && d->shmExcl[i] != m) return SQLITE_BUSY;
    for (int i = ofst; i < ofst + n; i++) if (!(m->heldShared & (1u << i))) { d->shmShared[i]++; m->heldShared |= 1u << i; }
    return SQLITE_OK;
  }
  for (int i = ofst; i < ofst + n; i++) {
    if (d->shmExcl[i] && d->shmExcl[i] != m) return SQLITE_BUSY;
    if (d->shmShared[i] - ((m->heldShared >> i) & 1) > 0) return SQLITE_BUSY;
  }
  for (int i = ofst; i < ofst + n; i++) d->shmExcl[i] = m;
  m->heldExcl |= mask;
  return SQLITE_OK;
}
static void mShmBarrier(sqlite3_file *f) {}
static int mShmUnmap(sqlite3_file *f, int deleteFlag) {
  MemFile *m = (MemFile*)f; MemData *d = m->d;
  mShmLock(f, 0, SQLITE_SHM_NLOCK, SQLITE_SHM_UNLOCK | SQLITE_SHM_EXCLUSIVE);
  if (deleteFlag && d->refs <= 1) { for (int i = 0; i < d->nShm; i++) free(d->shm[i]); free(d->shm); d->shm = 0; d->nShm = 0; }
  return SQLITE_OK;
}

static const sqlite3_io_methods memIo = { 2, mClose, mRead, mWrite, mTruncate, mSync, mSize, mLock, mUnlock, mCheck, mCtrl, mSector, mDev,
  mShmMap, mShmLock, mShmBarrier, mShmUnmap };

static int tmpCount = 0;
static int vOpen(sqlite3_vfs *v, const char *name, sqlite3_file *f, int flags, int *outFlags) {
  MemFile *m = (MemFile*)f; memset(m, 0, sizeof *m);
  char tmp[32];
  if (!name) { snprintf(tmp, sizeof tmp, "/tmp/etilqs_%d", ++tmpCount); name = tmp; }
  MemData *d = findData(name);
  /* 前に開いて閉じた物が、そのあと Java の側で消されていたら作り直す */
  if (d && d->refs <= 0 && d->persist && hook && !hook(6, name, 0, 0, 0, 0, 0)) { d->dead = 1; dropData(d); d = 0; }
  if (!d) {
    unsigned char *buf = 0; sqlite3_int64 len = 0;
    int r = hook ? hook(1, name, 0, 0, 0, &buf, &len) : 0;
    if (r != 2 && !(flags & SQLITE_OPEN_CREATE)) return SQLITE_CANTOPEN;
    d = calloc(1, sizeof *d); if (!d) { free(buf); return SQLITE_NOMEM; }
    d->name = strdup(name); d->next = files; files = d;
    d->persist = r != 0; d->dlo = 0x7fffffffffffffffLL; d->dhi = 0; d->hostSize = -1;
    if (r == 2) { d->buf = buf; d->size = d->cap = len; d->hostSize = len; }
  }
  d->refs++;
  m->d = d; m->delOnClose = (flags & SQLITE_OPEN_DELETEONCLOSE) != 0;
  m->base.pMethods = &memIo;
  if (outFlags) *outFlags = flags;
  return SQLITE_OK;
}
static int vDelete(sqlite3_vfs *v, const char *n, int sync) {
  MemData *d = findData(n);
  if (hook) hook(4, n, 0, 0, 0, 0, 0);
  if (!d) return SQLITE_OK;
  d->dead = 1; if (d->refs <= 0) dropData(d); return SQLITE_OK;
}
static int vAccess(sqlite3_vfs *v, const char *n, int fl, int *r) {
  MemData *d = findData(n);
  if (!d && hook) { *r = hook(6, n, 0, fl == SQLITE_ACCESS_EXISTS, 0, 0, 0) != 0; return SQLITE_OK; }
  *r = d && (fl != SQLITE_ACCESS_EXISTS || d->size > 0); return SQLITE_OK;
}
static int vFull(sqlite3_vfs *v, const char *n, int nOut, char *out) { sqlite3_snprintf(nOut, out, "%s", n); return SQLITE_OK; }
static unsigned int seed = 0x2545F491;
static int vRand(sqlite3_vfs *v, int n, char *out) { for (int i = 0; i < n; i++) { seed ^= seed << 13; seed ^= seed >> 17; seed ^= seed << 5; out[i] = (char)seed; } return n; }
static int vSleep(sqlite3_vfs *v, int us) { return us; }
// 時計は DexVM（Swift）から入れる（ミリ秒）
static sqlite3_int64 nowMs = 1765065600000LL;
void dexvm_sqlite_set_time(sqlite3_int64 ms) { nowMs = ms; }
static int vTime64(sqlite3_vfs *v, sqlite3_int64 *t) { *t = nowMs + 210866760000000LL; return SQLITE_OK; }
static int vTime(sqlite3_vfs *v, double *t) { sqlite3_int64 i; vTime64(v, &i); *t = i / 86400000.0; return SQLITE_OK; }
static int vErr(sqlite3_vfs *v, int n, char *o) { return 0; }

static sqlite3_vfs memVfs = { 2, sizeof(MemFile), 512, 0, "dexvm", 0, vOpen, vDelete, vAccess, vFull, 0, 0, 0, 0, vRand, vSleep, vTime, vErr, vTime64 };

int sqlite3_os_init(void) { return sqlite3_vfs_register(&memVfs, 1); }
int sqlite3_os_end(void) { return SQLITE_OK; }
