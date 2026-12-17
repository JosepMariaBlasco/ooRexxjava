package rexxjvm;

import java.io.FileDescriptor;
import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.ByteBuffer;
import java.nio.channels.FileChannel;
import java.nio.file.Files;
import java.nio.file.Path;

import run.endive.runtime.HostFunction;
import run.endive.runtime.Memory;

/**
 * The standard input when it is a regular file ({@code rexxj prog.rex < file}). Endive
 * gives descriptor 0 as a character device, without size or position, so that for the
 * interpreter it was a transient stream: CHARS() 1 where natively it is what is left of
 * the file, LINES(,"C") 1, no SEEK. Here the WASI calls that ask for them are answered for
 * descriptor 0 ({@link #over}); its reads go through WASI as any other standard input's.
 *
 * <p>The file begins for the program where it was when the run began: after
 * {@code (read x; rexx prog.rex) < file} the program reads what {@code read} left. Natively
 * the interpreter goes back to the beginning of the file and reads it whole (the user
 * decided against it, 17/12/2026). Its size is then what was left.
 */
abstract class StdinFile {
    private long start;

    /** Where the file is, as everybody who shares it sees it (the commands too). */
    abstract long position() throws IOException;
    abstract void position(long at) throws IOException;
    abstract long size() throws IOException;

    /** The file was there when the program began. */
    StdinFile begin(long at) { start = Math.max(0, at); return this; }

    /** The file is now where the program finds its beginning. */
    StdinFile begin() throws IOException {
        start = position();
        return this;
    }

    /** The process's own standard input, if it is a regular file; else null. */
    static StdinFile ofProcess() {
        try {
            FileChannel c = new FileInputStream(FileDescriptor.in).getChannel();   // never closed: it is not ours
            if (WinPath.WINDOWS) {
                // java.nio does not say what a handle is: a pipe or a device has no locks
                java.nio.channels.FileLock lock = c.tryLock(Long.MAX_VALUE - 1, 1, true);
                if (lock != null) lock.release();
            } else {
                Path p = Path.of("/proc/self/fd/0");
                if (!Files.isRegularFile(Files.exists(p) ? p : Path.of("/dev/fd/0"))) return null;
            }
            return of(c);
        } catch (IOException | RuntimeException x) {
            return null;
        }
    }

    static StdinFile of(FileChannel c) throws IOException {
        return new OfChannel(c).begin();
    }

    static final class OfChannel extends StdinFile {
        final FileChannel c;
        OfChannel(FileChannel c) { this.c = c; }
        @Override long position() throws IOException { return c.position(); }
        @Override void position(long at) throws IOException { c.position(at); }
        @Override long size() throws IOException { return c.size(); }

        /**
         * The file's reads, with nothing read ahead: a command that the program runs has the
         * same descriptor, and goes on where the program is (System.in reads 8 KB at a time).
         */
        InputStream stream() {
            return new InputStream() {
                @Override public int read() throws IOException {
                    byte[] b = new byte[1];
                    return read(b, 0, 1) < 0 ? -1 : b[0] & 0xff;
                }
                @Override public int read(byte[] b, int off, int len) throws IOException {
                    return len == 0 ? 0 : c.read(ByteBuffer.wrap(b, off, len));
                }
                @Override public int available() throws IOException {
                    return (int) Math.max(0, Math.min(Integer.MAX_VALUE, c.size() - c.position()));
                }
            };
        }
    }

    // ---- WASI -------------------------------------------------------------------------

    private static final int EINVAL = 28, EIO = 29;
    private static final int REGULAR_FILE = 4;
    /** FD_READ, FD_SEEK, FD_TELL, FD_FILESTAT_GET, POLL_FD_READWRITE */
    private static final long RIGHTS = 1L << 1 | 1L << 2 | 1L << 5 | 1L << 21 | 1L << 27;

    private interface Call { int apply(Memory m, long[] a) throws IOException; }

    /** Endive's functions, with those that ask about descriptor 0 answered here. */
    HostFunction[] over(HostFunction[] wasi) {
        HostFunction[] r = wasi.clone();
        for (int i = 0; i < r.length; i++) {
            Call call;
            switch (r[i].name()) {
                case "fd_fdstat_get": call = this::fdstat; break;
                case "fd_filestat_get": call = this::filestat; break;
                case "fd_seek": call = this::seek; break;
                case "fd_tell": call = (m, a) -> seek(m, new long[] { 0, 0, 1, a[1] }); break;
                default: continue;
            }
            HostFunction f = r[i];
            r[i] = new HostFunction(f.module(), f.name(), f.functionType(), (inst, a) -> {
                if ((int) a[0] != 0) return f.handle().apply(inst, a);
                try {
                    return new long[] { call.apply(inst.memory(), a) };
                } catch (IOException x) {
                    return new long[] { EIO };
                }
            });
        }
        return r;
    }

    private int fdstat(Memory m, long[] a) {
        int p = (int) a[1];
        m.writeLong(p, REGULAR_FILE);          // the type, and no flags
        m.writeLong(p + 8, RIGHTS);
        m.writeLong(p + 16, 0);
        return 0;
    }

    private int filestat(Memory m, long[] a) throws IOException {
        int p = (int) a[1];
        for (int i = 0; i < 64; i += 8) m.writeLong(p + i, 0);
        m.writeLong(p + 16, REGULAR_FILE);
        m.writeLong(p + 24, 1);                // links
        m.writeLong(p + 32, Math.max(0, size() - start));
        return 0;
    }

    private int seek(Memory m, long[] a) throws IOException {
        long to = a[1];
        int whence = (int) a[2];
        if (whence < 0 || whence > 2) return EINVAL;
        if (whence != 1 || to != 0) {
            to += whence == 0 ? start : whence == 1 ? position() : size();
            if (to < start) return EINVAL;
            position(to);
        }
        m.writeLong((int) a[3], whence == 1 && a[1] == 0 ? position() - start : to - start);
        return 0;
    }
}
