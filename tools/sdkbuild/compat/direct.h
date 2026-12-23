#pragma once
#include <unistd.h>
#ifdef _chdir
#undef _chdir
#endif
#ifdef _getcwd
#undef _getcwd
#endif
#ifndef _DIRECT_STUB_DEFINED
#define _DIRECT_STUB_DEFINED
static inline char *_getcwd(char *buf, int size) { return getcwd(buf, (size_t)size); }
static inline int _chdir(const char *path) { return chdir(path); }
static inline int _getdrive(void) { return 0; }
static inline int _chdrive(int drive) { (void)drive; return 0; }
#endif
