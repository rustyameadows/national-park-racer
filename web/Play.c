/* Launch the WebGPU build from a folder in the Linux file manager. */
#include <libgen.h>
#include <limits.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

int main(int argc, char **argv) {
    char path[PATH_MAX];
    ssize_t n = readlink("/proc/self/exe", path, sizeof(path) - 1);
    if (n <= 0 || (size_t)n >= sizeof(path) - 1) return 2;
    path[n] = 0;
    if (chdir(dirname(path)) != 0) return 3;
    execl("/usr/bin/python3", "python3", "-E", "-s", "-B", "./visit.py",
          argc > 1 && !strcmp(argv[1], "--skull") ? "--skull" : NULL, (char *) NULL);
    perror("Python 3");
    return 4;
}
