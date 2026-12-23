#pragma once
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <ctype.h>
#include <math.h>
#include <stdarg.h>
#include <stdint.h>
#include <unistd.h>
#include <limits.h>

#ifndef stricmp
#define stricmp strcasecmp
#endif
#ifndef strnicmp
#define strnicmp strncasecmp
#endif
#define _stricmp strcasecmp
#define _strnicmp strncasecmp
#define _snprintf snprintf
#define _vsnprintf vsnprintf

static inline char *itoa(int value, char *str, int base)
{
	char *p = str;
	bool neg = (base == 10 && value < 0);
	unsigned int v = neg ? (unsigned int)(-(long long)value) : (unsigned int)value;
	char tmp[32];
	int n = 0;
	if (v == 0) tmp[n++] = '0';
	while (v > 0) { int d = v % (unsigned int)base; tmp[n++] = (char)(d < 10 ? '0' + d : 'a' + d - 10); v /= (unsigned int)base; }
	if (neg) *p++ = '-';
	while (n > 0) *p++ = tmp[--n];
	*p = '\0';
	return str;
}

static inline void _strlwr(char *s) { while (s && *s) { if (*s >= 'A' && *s <= 'Z') *s += 32; s++; } }
static inline void _strupr(char *s) { while (s && *s) { if (*s >= 'a' && *s <= 'z') *s -= 32; s++; } }
