#pragma once
#include <stdint.h>
#include <windows.h>
#ifndef _PROCESS_STUB_DEFINED
#define _PROCESS_STUB_DEFINED
static inline uintptr_t _beginthreadex(void *sec, unsigned int stacksize, unsigned int (*func)(void *), void *arg, unsigned int initflags, unsigned int *tid)
{
	(void)sec; (void)stacksize; (void)initflags;
	void *vp = (void *)func;
	LPTHREAD_START_ROUTINE *fp = (LPTHREAD_START_ROUTINE *)vp;
	HANDLE h = CreateThread(NULL, 0, *fp, arg, 0, tid);
	return (uintptr_t)h;
}
#endif
