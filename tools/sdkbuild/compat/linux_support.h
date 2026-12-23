#pragma once
#define _POSIX
#define MAX_PATH 1024
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <dirent.h>
#include <sys/stat.h>
#include <sys/types.h>

struct FIND_DATA
{
	unsigned int dwFileAttributes;
	char cFileName[260];
	unsigned long long time_write;
};

struct _FindState
{
	DIR *dp;
	char *pat;
};

static inline int _find_scan_next(_FindState *st, FIND_DATA *fd)
{
	const char *pat = st->pat;
	const char *slash = strrchr(pat, '/');
	char dir[1024];
	const char *base = pat;
	if (slash) {
		size_t dl = (size_t)(slash - pat);
		if (dl == 0) dl = 1;
		if (dl >= sizeof(dir)) dl = sizeof(dir) - 1;
		memcpy(dir, pat, dl);
		dir[dl] = '\\0';
		base = slash + 1;
	} else {
		strncpy(dir, ".", sizeof(dir) - 1);
		dir[sizeof(dir) - 1] = '\\0';
	}
	char wbuf[300];
	strncpy(wbuf, base, sizeof(wbuf) - 1);
	wbuf[sizeof(wbuf) - 1] = '\\0';
	char *star = strchr(wbuf, '*');
	const char *suffix = star ? star + 1 : "";
	size_t slen = strlen(suffix);
	struct dirent *ep;
	while ((ep = readdir(st->dp)) != NULL) {
		if (star) {
			size_t nl = strlen(ep->d_name);
			if (nl < slen || strcmp(ep->d_name + nl - slen, suffix) != 0) continue;
		} else if (strcmp(ep->d_name, base) != 0) continue;
		strncpy(fd->cFileName, ep->d_name, sizeof(fd->cFileName) - 1);
		fd->cFileName[sizeof(fd->cFileName) - 1] = '\\0';
		char full[1100];
		snprintf(full, sizeof(full), "%s/%s", dir, ep->d_name);
		struct stat st2;
		if (stat(full, &st2) == 0) {
			fd->dwFileAttributes = S_ISDIR(st2.st_mode) ? S_IFDIR : 0;
			fd->time_write = (unsigned long long)st2.st_mtime;
		} else {
			fd->dwFileAttributes = 0;
			fd->time_write = 0;
		}
		return 0;
	}
	return 1;
}
static inline void *FindFirstFile(const char *pat, FIND_DATA *fd)
{
	const char *slash = strrchr(pat, '/');
	char dir[1024];
	if (slash) {
		size_t dl = (size_t)(slash - pat);
		if (dl == 0) dl = 1;
		if (dl >= sizeof(dir)) dl = sizeof(dir) - 1;
		memcpy(dir, pat, dl);
		dir[dl] = '\\0';
	} else {
		strncpy(dir, ".", sizeof(dir) - 1);
		dir[sizeof(dir) - 1] = '\\0';
	}
	DIR *dp = opendir(dir);
	if (!dp) return (void *)-1;
	_FindState *st = (_FindState *)calloc(1, sizeof(_FindState));
	if (!st) { closedir(dp); return (void *)-1; }
	st->dp = dp;
	st->pat = strdup(pat);
	if (_find_scan_next(st, fd) != 0) {
		closedir(dp);
		free(st->pat);
		free(st);
		return (void *)-1;
	}
	return (void *)st;
}
static inline int FindNextFile(void *h, FIND_DATA *fd)
{
	if (!h || h == (void *)-1) return 1;
	return _find_scan_next((_FindState *)h, fd);
}
static inline int FindClose(void *h)
{
	if (h && h != (void *)-1) {
		_FindState *st = (_FindState *)h;
		closedir(st->dp);
		free(st->pat);
		free(st);
	}
	return 1;
}
