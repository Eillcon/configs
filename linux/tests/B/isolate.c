#define _GNU_SOURCE
#include <dirent.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

/* Nothing linked to this test binary may spawn IPC or enumerate PTYs. */
pid_t __wrap_fork(void)
{
    if (!getenv("SIMULATE_LIVE_FAILURE")) _exit(90);
    errno = EAGAIN;
    return -1;
}

DIR *__wrap_opendir(const char *path)
{
    if (!getenv("SIMULATE_LIVE_FAILURE") || strcmp(path, "/proc")) _exit(91);
    errno = EACCES;
    return NULL;
}

int __real_renameat2(int, const char *, int, const char *, unsigned int);

int __wrap_renameat2(int srcfd, const char *src, int dstfd, const char *dst, unsigned int flags)
{
    if (getenv("FAIL_LAST") && strstr(dst, "/themes/current")) {
        errno = EIO;
        return -1;
    }
    return __real_renameat2(srcfd, src, dstfd, dst, flags);
}
