/* fifo.c -- what WASI's fstat says of a FIFO, a device or a file under Endive
 (st_mode's type and permission bits), and whether a read works; a
 measurement, not a test. Without compat/: libc's fstat as WASI gives it.
 Build and run with fifo.sh. */
#include <stdio.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/stat.h>
int main(int argc, char **argv) {
  int fd = open(argv[1], O_RDONLY);
  if (fd < 0) { perror("open"); return 1; }
  struct stat st;
  if (fstat(fd, &st) != 0) { perror("fstat"); return 1; }
  printf("st_mode=%o FIFO=%d REG=%d CHR=%d SOCK=%d IREAD=%d IWRITE=%d size=%lld\n",
    (unsigned)st.st_mode, S_ISFIFO(st.st_mode), S_ISREG(st.st_mode), S_ISCHR(st.st_mode),
    S_ISSOCK(st.st_mode), (st.st_mode & S_IREAD)!=0, (st.st_mode & S_IWRITE)!=0, (long long)st.st_size);
  char c; int n = read(fd, &c, 1); printf("read=%d c=%c\n", n, n>0?c:'-');
  return 0;
}
