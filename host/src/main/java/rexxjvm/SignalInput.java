package rexxjvm;

import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.ByteBuffer;
import java.nio.channels.AsynchronousCloseException;
import java.nio.channels.ClosedByInterruptException;
import java.nio.channels.FileChannel;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardOpenOption;

/**
 * A standard input whose reads a signal ends, as natively: there {@code read()} fails
 * (EINTR), and LINEIN, PULL... give way to the HALT at once, without waiting for a line.
 *
 * <p>Java starts an interrupted {@code read()} again, so System.in cannot do it; but
 * closing a channel wakes the thread that is blocked in it. So the terminal, or the pipe,
 * is opened again by its name in {@code /proc}, and the signal closes that channel, not
 * the process's descriptor; the next read opens another. Nothing is lost: what has not
 * been read stays in the terminal or the pipe. Only the main thread's reads, since natively
 * the signal goes to that thread: the others have a channel of their own.
 *
 * <p>Not for a regular file (its reads do not wait, and the new descriptor would have an
 * offset of its own) nor a named FIFO (opening it waits for a writer). Linux only.
 */
final class SignalInput extends InputStream {
    /** A signal ended the read. */
    static final class Ended extends IOException {
        private static final long serialVersionUID = 1;
        Ended() { super("a signal ended the read"); }
    }

    private final Path path;
    /** Only asked what is there (LINES(), CHARS(): FIONREAD); a channel of a pipe says 0. */
    private final FileInputStream there;
    private FileChannel main, others;
    /** The main thread is in a read, or about to be. */
    private boolean waiting;

    private SignalInput(Path path) throws IOException {
        this.path = path;
        there = new FileInputStream(path.toFile());      // another user's terminal (su): not allowed
    }

    /** The input that path (/proc/PID/fd/0) names, if it is of the kind this is for; else plain. */
    static InputStream of(Path path, InputStream plain) {
        if (WinPath.WINDOWS) return Console.is() ? new Console(plain) : plain;
        try {
            String at = Files.readSymbolicLink(path).toString();
            if (!at.startsWith("pipe:[") && !Terminal.named(at)) return at.startsWith("/dev/") ? new Device(plain) : plain;
            return new SignalInput(path);
        } catch (IOException | RuntimeException x) {
            return plain;
        }
    }

    /** A terminal that the program opens by its name (Ttys); it fails if it cannot be read. */
    static SignalInput terminal(Path path) throws IOException { return new SignalInput(path); }

    /**
     * A device that is not a terminal (/dev/null, /dev/zero): it may not know how many bytes
     * are waiting, and then whether there are any is seen by reading one, which is kept for
     * the next read, as natively (SysFile::hasData(), ooRexx's bug #2251).
     */
    static final class Device extends java.io.FilterInputStream {
        private int kept = -1;
        Device(InputStream in) { super(in); }
        @Override public synchronized int available() throws IOException {
            if (kept < 0) kept = in.read();
            return kept < 0 ? 0 : 1;
        }
        @Override public int read() throws IOException {
            byte[] b = new byte[1];
            return read(b, 0, 1) < 0 ? -1 : b[0] & 0xff;
        }
        @Override public int read(byte[] b, int off, int len) throws IOException {
            if (len == 0) return 0;
            synchronized (this) {
                if (kept >= 0) {
                    b[off] = (byte) kept;
                    kept = -1;
                    return 1;
                }
            }
            return in.read(b, off, len);
        }
    }

    /**
     * Windows' console: Ctrl+C ends the read there, with nothing read, and the handler runs
     * in a thread of its own, which may come later: the program went on for some clauses, or
     * ended, before its HALT (native ooRexx has this race too). So a read that gives nothing
     * waits a little for a signal; with none it was Ctrl+Z, the end of the input.
     */
    static final class Console extends java.io.FilterInputStream {
        private static final int WAIT = 250;            // ms; the JVM takes a few to tell a signal

        Console(InputStream in) { super(in); }

        static boolean is() {
            int t = Terminal.terminal(0);
            return t == 1 || t == -1 && System.console() != null;       // -1: Java 21 and older
        }

        @Override public int read() throws IOException {
            byte[] b = new byte[1];
            return read(b, 0, 1) < 0 ? -1 : b[0] & 0xff;
        }

        @Override public int read(byte[] b, int off, int len) throws IOException {
            Run run = Run.current();
            int before = run == null ? 0 : run.signalCount;
            int n = in.read(b, off, len);
            if (n >= 0 || run == null || !run.signalWaiting) return n;
            try {
                for (int i = 0; run.signalCount == before && i < WAIT; i++) Thread.sleep(1);
            } catch (InterruptedException x) {
                Thread.currentThread().interrupt();
                return n;
            }
            // the HALT comes before the next clause. Not Ended, an error, which the stream would
            // keep: natively the next read there is as good as any
            run.awaitHalts();
            return n;
        }
    }

    private FileChannel open() throws IOException { return FileChannel.open(path, StandardOpenOption.READ); }

    /** A signal has come: it ends the main thread's read. */
    synchronized void signal() {
        if (!waiting) return;
        try { main.close(); } catch (IOException x) { /* closed anyway */ }
    }

    @Override public int read() throws IOException {
        byte[] b = new byte[1];
        return read(b, 0, 1) < 0 ? -1 : b[0] & 0xff;
    }

    @Override public int read(byte[] b, int off, int len) throws IOException {
        if (len == 0) return 0;
        Run run = Run.current();
        boolean isMain = run != null && run.isMain();
        FileChannel c;
        synchronized (this) {
            if (isMain) {
                if (main == null || !main.isOpen()) main = open();
                c = main;
                waiting = true;
            } else {
                if (others == null || !others.isOpen()) others = open();
                c = others;
            }
        }
        try {
            return c.read(ByteBuffer.wrap(b, off, len));
        } catch (ClosedByInterruptException x) {
            throw x;                           // the run ends
        } catch (AsynchronousCloseException x) {
            throw new Ended();
        } catch (java.nio.channels.ClosedChannelException x) {
            throw new Ended();                 // the signal came just before the read
        } finally {
            if (isMain) synchronized (this) { waiting = false; }
        }
    }

    @Override public int available() throws IOException { return there.available(); }

    @Override public synchronized void close() throws IOException {
        there.close();
        if (main != null) main.close();
        if (others != null) others.close();
    }
}
