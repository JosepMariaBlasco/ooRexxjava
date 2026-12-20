package rexxjvm;

import run.endive.runtime.HostFunction;
import run.endive.wasm.types.ValType;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

/**
 * The terminal: whether a standard stream is one ({@code isatty()}) and
 * {@code SysGetKey()}'s keys, without waiting for Enter (orxWasmReadKey(), SysWasmHost.hpp).
 *
 * <p>Java has no way to set a terminal. On Unix {@code stty} does it, on the standard input
 * (the client's, in a warm JVM), as {@code SysGetKey()} does natively: no lines, and no
 * echo if not asked for; then it is put back as it was. On Windows, {@link Win32} (Java 22
 * and later), as natively: Ctrl+C is a key there. Without them the key needs Enter, as before. Where a client's streams are
 * relayed, the client reads the key ({@link Relay#readKey}).
 */
final class Terminal {
    private Terminal() {}

    /** orxWasmReadKey()'s answers that are not a key. */
    static final int END = -1, NO_WAY = -2;

    static List<HostFunction> functions() {
        List<ValType> i32 = List.of(ValType.I32);
        return List.of(
            new HostFunction("rexxjvm", "stream_terminal", i32, i32, (inst, a) -> new long[] { terminal((int) a[0]) }),
            new HostFunction("rexxjvm", "read_key", i32, i32, (inst, a) -> new long[] { readKey(a[0] != 0) }));
    }

    /** Whether a standard stream of the run is a terminal: 1, 0; -1, what WASI says. */
    static int terminal(int fd) {
        Run r = Run.current();
        // a run with streams of its own says so to WASI (Run.Options.inTty...)
        if (r != null && (fd == 0 ? r.in : fd == 1 ? r.out : r.err) != null) return -1;
        if (WinPath.WINDOWS) return Win32.console(fd);
        try {
            String at = Files.readSymbolicLink(Path.of("/proc/self/fd/" + fd)).toString();
            return named(at) ? 1 : 0;
        } catch (IOException | UnsupportedOperationException x) {
            return -1;                        // no /proc
        }
    }

    /** Whether a device's name is a terminal's. */
    static boolean named(String device) {
        return device.startsWith("/dev/pts/") || device.startsWith("/dev/tty") || device.equals("/dev/console");
    }

    static int readKey(boolean echo) {
        Run run = Run.current();
        if (run == null) return NO_WAY;
        int key = readKey(run, echo);
        if (key == END) run.awaitHalts();                       // a signal has ended the wait
        return key;
    }

    private static int readKey(Run run, boolean echo) {
        InputStream in = run.in != null ? run.in : System.in;
        run.flush();
        synchronized (run.key) {
            if (run.relay != null) return run.relay.readKey(echo);  // the client has the terminal
            if (WinPath.WINDOWS) return run.in != null ? NO_WAY : Win32.readKey(run, echo);
            if (run.in != null && run.cmdIn == null) return NO_WAY;
            ProcessBuilder.Redirect tty = run.cmdIn != null ? run.cmdIn : ProcessBuilder.Redirect.INHERIT;
            String saved = stty(tty, "-g");
            if (saved == null || saved.isBlank()) return NO_WAY;
            String back = saved.trim();
            // put back too if the run ends, or a signal ends the JVM, while it waits
            Runnable restore = () -> stty(tty, back);
            run.terminal = restore;
            try {
                return key(run, in, tty, echo);
            } finally {
                run.terminal = null;
                boolean interrupted = Thread.interrupted();       // a run that ends: stty must still run
                restore.run();
                if (interrupted) Thread.currentThread().interrupt();
            }
        }
    }

    /** A read gives nothing after this long, so that the wait sees a signal. In tenths of a second. */
    private static final String TENTHS = "1";

    private static int key(Run run, InputStream in, ProcessBuilder.Redirect tty, boolean echo) {
        String[] raw = { "-icanon", echo ? "echo" : "-echo", "min", "0", "time", TENTHS };
        if (stty(tty, raw) == null) return NO_WAY;
        // stopped (Ctrl-Z) and continued (fg): the shell has put its own settings, and the
        // read goes on waiting with them. A thread whose sleeps took too long sees it
        Object done = new Object();
        boolean[] over = { false };
        Thread watch = new Thread(() -> {
            synchronized (done) {
                for (long t = System.nanoTime(); !over[0]; t = System.nanoTime()) {
                    try { done.wait(100); } catch (InterruptedException x) { return; }
                    if (!over[0] && System.nanoTime() - t > 1_000_000_000L) stty(tty, raw);
                }
            }
        }, "rexxjvm-terminal");
        watch.setDaemon(true);
        watch.start();
        try {
            return read(run, in);
        } finally {
            // not between the settings it makes and the ones put back
            synchronized (done) {
                over[0] = true;
                done.notifyAll();
            }
        }
    }

    private static int read(Run run, InputStream in) {
        int signals = run.signalCount, atOnce = 0;
        long before = System.nanoTime();
        for (;;) {
            int key;
            try {
                key = in.read();
            } catch (IOException x) {
                return END;                   // the terminal went away, or the run ended
            }
            if (key >= 0) return key;
            // a signal that has a handler ends the wait, as natively: HALT at the next clause
            if (run.signalCount != signals || run.ended()) return END;
            long now = System.nanoTime(), ms = (now - before) / 1_000_000;
            // nothing, and at once: not the time that passed, but the end of the input
            atOnce = ms < 20 ? atOnce + 1 : 0;
            if (atOnce == 20) return END;
            before = now;
        }
    }

    /** What stty says of the terminal; null if it fails. */
    private static String stty(ProcessBuilder.Redirect tty, String... args) {
        List<String> command = new ArrayList<>(List.of("stty"));
        command.addAll(Arrays.asList(args));
        try {
            Process p = new ProcessBuilder(command).redirectInput(tty)
                .redirectError(ProcessBuilder.Redirect.to(new File("/dev/null"))).start();
            ByteArrayOutputStream said = new ByteArrayOutputStream();
            p.getInputStream().transferTo(said);
            return p.waitFor() == 0 ? said.toString(StandardCharsets.ISO_8859_1) : null;
        } catch (IOException x) {
            return null;
        } catch (InterruptedException x) {
            Thread.currentThread().interrupt();
            return null;
        }
    }
}
