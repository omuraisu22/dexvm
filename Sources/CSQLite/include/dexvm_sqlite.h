#include "sqlite3.h"
void dexvm_sqlite_set_time(sqlite3_int64 ms);

/* iPad の側へ置くファイル（DexVM の Swift が答える）。op:
   1 = 読む（*out に malloc した中身・*outLen に大きさ。戻り値 2 = あった、1 = 置き場だが無い、0 = 置き場でない）
   2 = 書く（buf・a = 場所・b = 長さ） 3 = 大きさを a にする 4 = 消す 5 = 書いた分を送る 6 = あるか（戻り値 1 / 0） */
typedef int (*dexvm_sqlite_hook_t)(int op, const char *name, const unsigned char *buf, sqlite3_int64 a, sqlite3_int64 b, unsigned char **out, sqlite3_int64 *outLen);
void dexvm_sqlite_set_hook(dexvm_sqlite_hook_t h);
/* hook の 1 で返す中身の入れ物（memvfs.c が free する） */
unsigned char *dexvm_sqlite_malloc(sqlite3_int64 n);
