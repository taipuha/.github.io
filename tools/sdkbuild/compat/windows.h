#pragma once
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <unistd.h>
#include <pthread.h>
#ifndef _WINDOWS_STUB_DEFINED
#define _WINDOWS_STUB_DEFINED
typedef int BOOL;
typedef unsigned int DWORD;
typedef void *HANDLE;
typedef void *HWND;
typedef void *HINSTANCE;
typedef unsigned int UINT;
typedef uint8_t BYTE;
typedef unsigned short WORD;
typedef long LONG;
typedef void *LPVOID;
typedef pthread_mutex_t CRITICAL_SECTION;
#ifndef TRUE
#define TRUE 1

static inline unsigned int GetModuleFileName(void *h, char *buf, unsigned int size)
{
	(void)h;
	if (!buf || size == 0) return 0;
	ssize_t n = readlink("/proc/self/exe", buf, size - 1);
	if (n <= 0) { buf[size - 1] = '\0'; return 0; }
	buf[n] = '\0';
	return (unsigned int)n;
}

static inline unsigned int GetTempPath(unsigned int nBufferLength, char *lpBuffer)
{
	const char *t = "/tmp/";
	if (!lpBuffer) return (unsigned int)strlen(t) + 1;
	snprintf(lpBuffer, nBufferLength, "%s", t);
	return (unsigned int)strlen(t);
}
static inline unsigned int GetTempFileName(const char *lpPathName, const char *lpPrefixString, unsigned int uUnique, char *lpTempFileName)
{
	static int counter = 0;
	counter++;
	snprintf(lpTempFileName, 260, "%s%s%u%x.tmp", lpPathName ? lpPathName : "/tmp/", lpPrefixString ? lpPrefixString : "tmp", uUnique, counter);
	return 0;
}
#endif
#ifndef FALSE
#define FALSE 0
#endif
#define WINAPI
#define INVALID_FILE_ATTRIBUTES 0xFFFFFFFFu
#define INFINITE 0xFFFFFFFFu
#define WAIT_OBJECT_0 0u
#define IDLE_PRIORITY_CLASS 0x40
#define THREAD_PRIORITY_LOWEST (-2)
#define THREAD_PRIORITY_BELOW_NORMAL (-1)
#define THREAD_PRIORITY_NORMAL 0
#define THREAD_PRIORITY_ABOVE_NORMAL 1
#define THREAD_PRIORITY_HIGHEST 2
#define THREAD_PRIORITY_IDLE (-15)
#define FOREGROUND_BLUE 0x0001
#define FOREGROUND_GREEN 0x0002
#define FOREGROUND_RED 0x0004
#define FOREGROUND_INTENSITY 0x0008
#define BACKGROUND_BLUE 0x0010
#define BACKGROUND_GREEN 0x0020
#define BACKGROUND_RED 0x0040
#define BACKGROUND_INTENSITY 0x0080
#define STD_OUTPUT_HANDLE ((unsigned int)-11)
#define STD_ERROR_HANDLE ((unsigned int)-12)
#define STD_INPUT_HANDLE ((unsigned int)-10)

static inline unsigned int GetFileAttributes(const char *pFileName)
{
	struct stat st;
	return (pFileName && stat(pFileName, &st) == 0) ? 0x20u : 0xFFFFFFFFu;
}
static inline BOOL GetUserName(char *buf, unsigned int *size)
{
	if (!buf || !size) return FALSE;
	const char *nm = "nordgrad";
	unsigned int n = 0;
	while (nm[n] && n + 1 < *size) { buf[n] = nm[n]; n++; }
	buf[n] = '\0';
	*size = n + 1;
	return TRUE;
}
typedef void *LPTHREAD_START_ROUTINE(void *);
struct _ThreadHandle { pthread_t tid; void *fnptr; void *arg; };
typedef struct _ThreadHandle _ThreadHandle;
static inline void *_thread_trampoline(void *p)
{
	_ThreadHandle *h = (_ThreadHandle *)p;
	LPTHREAD_START_ROUTINE *fn = (LPTHREAD_START_ROUTINE *)h->fnptr;
	return (*fn)(h->arg);
}
static inline HANDLE CreateThread(void *sa, unsigned int stack, LPTHREAD_START_ROUTINE fn, void *arg, unsigned int flags, unsigned int *tid)
{
	(void)sa; (void)stack; (void)flags;
	_ThreadHandle *h = (_ThreadHandle *)calloc(1, sizeof(_ThreadHandle));
	if (!h) return NULL;
	h->fnptr = (void *)fn; h->arg = arg;
	if (pthread_create(&h->tid, NULL, _thread_trampoline, h) != 0) { free(h); return NULL; }
	if (tid) *tid = (unsigned int)(uintptr_t)h;
	return (HANDLE)h;
}
static inline BOOL SetThreadPriority(HANDLE h, int pri) { (void)h; (void)pri; return TRUE; }
static inline unsigned int WaitForMultipleObjects(unsigned int n, const HANDLE *objs, BOOL waitAll, unsigned int ms)
{
	(void)waitAll; (void)ms;
	for (unsigned int i = 0; i < n; i++) {
		_ThreadHandle *h = (_ThreadHandle *)objs[i];
		if (h) pthread_join(h->tid, NULL);
	}
	return WAIT_OBJECT_0;
}
static inline unsigned int WaitForSingleObject(HANDLE h, unsigned int ms)
{
	(void)ms;
	_ThreadHandle *t = (_ThreadHandle *)h;
	if (t) pthread_join(t->tid, NULL);
	return WAIT_OBJECT_0;
}
static inline BOOL CloseHandle(HANDLE h)
{
	if (h) free((_ThreadHandle *)h);
	return TRUE;
}
static inline void InitializeCriticalSection(CRITICAL_SECTION *cs)
{
	if (cs) pthread_mutex_init(cs, NULL);
}
static inline void EnterCriticalSection(CRITICAL_SECTION *cs)
{
	if (cs) pthread_mutex_lock(cs);
}
static inline void LeaveCriticalSection(CRITICAL_SECTION *cs)
{
	if (cs) pthread_mutex_unlock(cs);
}
static inline void DeleteCriticalSection(CRITICAL_SECTION *cs)
{
	if (cs) pthread_mutex_destroy(cs);
}
struct SYSTEM_INFO;
typedef struct SYSTEM_INFO SYSTEM_INFO;
struct SYSTEM_INFO
{
	unsigned int dwNumberOfProcessors;
	unsigned int wProcessorArchitecture;
	unsigned int dwPageSize;
	void *lpMinimumApplicationAddress;
	void *lpMaximumApplicationAddress;
	unsigned int dwActiveProcessorMask;
};
static inline void GetSystemInfo(SYSTEM_INFO *info)
{
	if (!info) return;
	long n = sysconf(_SC_NPROCESSORS_ONLN);
	info->dwNumberOfProcessors = (n > 0) ? (unsigned int)n : 1u;
}
static inline BOOL SetPriorityClass(HANDLE h, unsigned int pri) { (void)h; (void)pri; return TRUE; }
static inline HANDLE GetCurrentProcess(void) { return (HANDLE)(uintptr_t)getpid(); }
static inline BOOL TerminateProcess(HANDLE h, unsigned int code) { (void)h; _exit((int)code); return FALSE; }
static inline void OutputDebugString(const char *str) { if (str) fputs(str, stderr); }
static inline unsigned int GetLastError(void) { return 0; }
static inline HANDLE CreateEvent(void *sa, BOOL manualReset, BOOL initialState, const char *name)
{
	(void)sa; (void)manualReset; (void)initialState; (void)name;
	return (HANDLE)calloc(1, 1);
}
static inline BOOL SetEvent(HANDLE h) { (void)h; return TRUE; }
static inline BOOL ResetEvent(HANDLE h) { (void)h; return TRUE; }
static inline HANDLE CreateSemaphore(void *sa, LONG initialCount, LONG maxCount, const char *name)
{
	(void)sa; (void)initialCount; (void)maxCount; (void)name;
	return (HANDLE)calloc(1, 1);
}
static inline BOOL ReleaseSemaphore(HANDLE h, LONG releaseCount, LONG *previousCount)
{
	(void)h; (void)releaseCount;
	if (previousCount) *previousCount = 0;
	return TRUE;
}
struct CONSOLE_SCREEN_BUFFER_INFO;
typedef struct CONSOLE_SCREEN_BUFFER_INFO CONSOLE_SCREEN_BUFFER_INFO;
struct CONSOLE_SCREEN_BUFFER_INFO
{
	struct { short X; short Y; } dwSize;
	struct { short X; short Y; } dwCursorPosition;
	unsigned short wAttributes;
	struct { short Left; short Top; short Right; short Bottom; } srWindow;
	struct { long X; long Y; } dwMaximumWindowSize;
};
static inline HANDLE GetStdHandle(unsigned int nStdHandle) { (void)nStdHandle; return (HANDLE)(uintptr_t)2; }
static inline BOOL SetConsoleTextAttribute(HANDLE h, unsigned short wAttributes) { (void)h; (void)wAttributes; return TRUE; }
static inline BOOL GetConsoleScreenBufferInfo(HANDLE h, CONSOLE_SCREEN_BUFFER_INFO *info)
{
	(void)h;
	if (info) { memset(info, 0, sizeof(*info)); info->wAttributes = 7; }
	return TRUE;
}
static inline int getch(void) { return getchar(); }
#endif
