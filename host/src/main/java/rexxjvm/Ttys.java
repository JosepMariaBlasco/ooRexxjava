package rexxjvm;

import java.io.IOException;
import java.io.InputStream;
import java.nio.ByteBuffer;
import java.nio.channels.FileChannel;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.InvalidPathException;
import java.nio.file.Path;
import java.nio.file.StandardOpenOption;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicInteger;

import run.endive.runtime.HostFunction;
import run.endive.runtime.Memory;

/**
 * Terminals that the program opens by name ({@code /dev/tty}, {@code /dev/pts/0}).
 * Through Endive they were files of a type it does not know: not a terminal for the
 * interpreter (what is written waited in a buffer, LINES() waited for a line), and a
 * signal did not end their reads. Here the WASI calls that open and use one are answered
 * ({@link #over}), with descriptors of our own, above Endive's.
 *
 * <p>{@code /dev/tty} is the terminal of the process that opens it. In a warm JVM that is
 * the client, not the server, which has none: the client opens it, reads it and writes it
 * ({@link Relay}, its {@code 'T'} frames), whether the standard streams are relayed or not.
 *
 * <p>Not on Windows, where the devices (CON...) are FileSys's.
 */
final class Ttys {
    /** One open terminal. */
    private static final class Tty {
        final InputStream in;                  // null: not opened to read
        final FileChannel out;                 // null: not opened to write, or the client's
        final Relay client;                    // null: opened here
        final boolean writes;
        Tty(InputStream in, FileChannel out, Relay client, boolean writes) {
            this.in = in;
            this.out = out;
            this.client = client;
            this.writes = writes;
        }
        void close() {
            try {
                if (client == null && in != null) in.close();
                if (out != null) out.close();
            } catch (IOException x) {
                // closed anyway
            }
        }
    }

    private static final int BASE = 0x20000000;
    private static final int CHUNK = Relay.CHUNK;
    // WASI's
    private static final int EACCES = 2, EBADF = 8, EINTR = 27, EIO = 29, ENOENT = 44, ENXIO = 60, ESPIPE = 70;
    private static final int CHARACTER_DEVICE = 2, O_DIRECTORY = 2, O_EXCL = 4, ROOT = 3;
    private static final long FD_READ = 1L << 1, FD_WRITE = 1L << 6, OTHERS = 1L << 3 | 1L << 21 | 1L << 27;

    private final Run run;
    private final Map<Integer, Tty> open = new ConcurrentHashMap<>();
    private final AtomicInteger next = new AtomicInteger(BASE);

    Ttys(Run run) { this.run = run; }

    /** A signal has come: it ends the main thread's read (SignalInput; the client ends its own). */
    void signal() {
        for (Tty t : open.values()) if (t.in instanceof SignalInput) ((SignalInput) t.in).signal();
    }

    /** The run has ended. */
    void close() {
        for (Integer fd : open.keySet()) {
            Tty t = open.remove(fd);
            if (t != null) t.close();
        }
    }

    // ---- WASI -------------------------------------------------------------------------

    private interface Call { int apply(Memory m, long[] a, Tty t) throws IOException; }

    /** The functions given, with those that open or use a terminal answered here. */
    HostFunction[] over(HostFunction[] wasi) {
        HostFunction[] r = wasi.clone();
        for (int i = 0; i < r.length; i++) {
            HostFunction f = r[i];
            Call call;
            switch (f.name()) {
                case "path_open":
                    r[i] = new HostFunction(f.module(), f.name(), f.functionType(), (inst, a) -> {
                        int rc = pathOpen(inst.memory(), a);
                        return rc < 0 ? f.handle().apply(inst, a) : new long[] { rc };
                    });
                    continue;
                case "poll_oneoff":
                    r[i] = new HostFunction(f.module(), f.name(), f.functionType(), (inst, a) ->
                        poll(inst.memory(), a) ? new long[] { 0 } : f.handle().apply(inst, a));
                    continue;
                case "fd_read": call = this::read; break;
                case "fd_write": call = this::write; break;
                case "fd_close": call = (m, a, t) -> { open.remove((int) a[0]); t.close(); return 0; }; break;
                case "fd_fdstat_get": call = Ttys::fdstat; break;
                case "fd_filestat_get": call = Ttys::filestat; break;
                case "fd_fdstat_set_flags": call = (m, a, t) -> 0; break;
                case "fd_seek": case "fd_tell": call = (m, a, t) -> ESPIPE; break;
                default: continue;
            }
            r[i] = new HostFunction(f.module(), f.name(), f.functionType(), (inst, a) -> {
                Tty t = (int) a[0] >= BASE ? open.get((int) a[0]) : null;
                if (t == null) return f.handle().apply(inst, a);
                try {
                    return new long[] { call.apply(inst.memory(), a, t) };
                } catch (IOException x) {
                    return new long[] { EIO };
                }
            });
        }
        return r;
    }

    /** -1: not a terminal, for Endive; else 0 or an error. */
    private int pathOpen(Memory m, long[] a) {
        // the interpreter's names come absolute, relative to the only directory, "/"
        if ((int) a[0] != ROOT || ((int) a[4] & (O_DIRECTORY | O_EXCL)) != 0) return -1;
        byte[] name = m.readBytes((int) a[2], (int) a[3]);
        Path p = terminal(new String(name, StandardCharsets.UTF_8));
        if (p == null) return -1;
        boolean reads = (a[5] & FD_READ) != 0, writes = (a[5] & FD_WRITE) != 0;
        boolean own = p.toString().equals("/dev/tty");
        Tty t = null;
        if (run.ttyClient != null && (own || clients(p))) {
            Relay client = run.ttyClient.get();
            int rc = client.ttyOpen();
            if (rc == 0) t = new Tty(reads ? client.tty : null, null, client, writes);
            else if (own) return rc == 6 ? ENXIO : rc == 13 ? EACCES : rc == 2 ? ENOENT : EIO;    // its errno
        }
        if (t == null) {
            InputStream in = null;
            try {
                if (reads) in = SignalInput.terminal(p);
                t = new Tty(in, writes ? FileChannel.open(p, StandardOpenOption.WRITE) : null, null, writes);
            } catch (IOException x) {
                if (in != null) try { in.close(); } catch (IOException y) { /* closed anyway */ }
                // /dev/tty is there and may be opened by all: what fails is that there is no terminal
                return !Files.exists(p) ? ENOENT : !own && !(Files.isReadable(p) && Files.isWritable(p)) ? EACCES
                    : own ? ENXIO : EIO;
            }
        }
        int fd = next.getAndIncrement();
        open.put(fd, t);
        m.writeI32((int) a[8], fd);
        return 0;
    }

    /** The terminal that a name relative to "/" names; null if it is none. */
    private static Path terminal(String name) {
        if (!name.contains("dev/")) return null;
        try {
            Path p = Path.of("/" + name).normalize();
            String s = p.toString();
            // a character device: /dev/ttyfoo may be a file that the program creates
            return Terminal.named(s) && Files.exists(p) && !Files.isRegularFile(p) && !Files.isDirectory(p) ? p : null;
        } catch (InvalidPathException x) {
            return null;
        }
    }

    /**
     * Whether a terminal is one of the client's standard streams: then it is taken for its
     * /dev/tty, so that what is written there keeps its order with what is said, and it is
     * not read here while the client is stopped.
     */
    private boolean clients(Path p) {
        for (int fd = 0; fd < 3; fd++) {
            try {
                if (Files.readSymbolicLink(Path.of("/proc/" + run.pid + "/fd/" + fd)).equals(p)) return true;
            } catch (IOException | RuntimeException x) {
                // no /proc, or not ours to look at
            }
        }
        return false;
    }

    private int read(Memory m, long[] a, Tty t) throws IOException {
        if (t.in == null) return EBADF;
        int iovs = (int) a[1], n = (int) a[2], total = 0;
        for (int i = 0; i < n; i++) total = Math.min(CHUNK, total + Math.min(CHUNK, Math.max(0, m.readInt(iovs + 8 * i + 4))));
        byte[] b = new byte[total];
        int got;
        try {
            got = Math.max(0, t.in.read(b, 0, total));
        } catch (SignalInput.Ended x) {
            run.awaitHalts();                  // the HALT comes before the next clause
            return EINTR;
        }
        for (int i = 0, at = 0; at < got; i++) {
            int k = Math.min(got - at, Math.max(0, m.readInt(iovs + 8 * i + 4)));
            m.write(m.readInt(iovs + 8 * i), b, at, k);
            at += k;
        }
        m.writeI32((int) a[3], got);
        return 0;
    }

    private int write(Memory m, long[] a, Tty t) throws IOException {
        if (!t.writes) return EBADF;
        run.flush();                           // what was said before comes before
        int iovs = (int) a[1], total = 0;
        for (int i = 0; i < (int) a[2]; i++) {
            int len = m.readInt(iovs + 8 * i + 4);
            if (len <= 0) continue;
            byte[] b = m.readBytes(m.readInt(iovs + 8 * i), len);
            if (t.client != null) t.client.ttyWrite(b);
            else for (ByteBuffer out = ByteBuffer.wrap(b); out.hasRemaining(); ) t.out.write(out);
            total += len;
        }
        m.writeI32((int) a[3], total);
        return 0;
    }

    private static int fdstat(Memory m, long[] a, Tty t) {
        int p = (int) a[1];
        m.writeLong(p, CHARACTER_DEVICE);      // and no flags
        // without FD_SEEK and FD_TELL: a terminal, for wasi-libc's isatty()
        m.writeLong(p + 8, OTHERS | (t.in != null ? FD_READ : 0) | (t.writes ? FD_WRITE : 0));
        m.writeLong(p + 16, 0);
        return 0;
    }

    private static int filestat(Memory m, long[] a, Tty t) {
        int p = (int) a[1];
        for (int i = 0; i < 64; i += 8) m.writeLong(p + i, 0);
        m.writeLong(p + 16, CHARACTER_DEVICE);
        m.writeLong(p + 24, 1);                // links
        return 0;
    }

    /**
     * poll_oneoff() with one of our descriptors: wasi-libc's ioctl(FIONREAD), which asks
     * what there is to read with a clock of no time beside it. Never waits.
     */
    private boolean poll(Memory m, long[] a) {
        int in = (int) a[0], out = (int) a[1], n = (int) a[2], events = 0;
        boolean ours = false;
        for (int i = 0; i < n; i++) {
            int s = in + 48 * i;
            if (m.read(s + 8) != 0 && open.containsKey(m.readInt(s + 16))) ours = true;
        }
        if (!ours) return false;
        for (int i = 0; i < n; i++) {
            int s = in + 48 * i, type = m.read(s + 8);      // 0 a clock, 1 to read, 2 to write
            Tty t = type == 0 ? null : open.get(m.readInt(s + 16));
            long there = 0;
            int error = 0;
            if (type != 0 && t == null) continue;
            if (type == 1) {
                try {
                    if (t.in == null) error = EBADF; else there = t.in.available();
                } catch (IOException x) {
                    error = EIO;
                }
                if (there == 0 && error == 0) continue;
            }
            int e = out + 32 * events++;
            for (int k = 0; k < 32; k += 8) m.writeLong(e + k, 0);
            m.writeLong(e, m.readLong(s));
            m.writeI32(e + 8, error | type << 16);
            m.writeLong(e + 16, there);
        }
        m.writeI32((int) a[3], events);
        return true;
    }
}
