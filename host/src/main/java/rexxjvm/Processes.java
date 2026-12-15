package rexxjvm;

import run.endive.runtime.HostFunction;
import run.endive.runtime.Memory;
import run.endive.wasm.types.ValType;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.DirectoryStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;

/**
 * What RexxUtil asks about the process ({@code SysQueryProcess}, {@code SysSetPriority}:
 * common/platform/java/SysWasmHostJava.cpp): its group, its priority, what it has used, its
 * umask. The process is the one that runs the program: this JVM, whose use of the processor
 * and the memory includes the JVM's own. Java tells none of it: on Linux it comes from
 * {@code /proc}, on Windows from {@link Win32} (Java 22 and later), elsewhere the group and
 * the priority from {@code ps}. What cannot be told is said so, never made up.
 *
 * <p>In a warm JVM ({@link Server}) the process the program knows, by its id, is the
 * client. Its group and umask are the client's; the priority and what was used are the
 * server's, which does the work (but the processor time, that of the run's own threads),
 * and the priority cannot be set: it would be every run's.
 */
final class Processes {
    private Processes() {}

    /** SysWasmHostJava.cpp's answers of setpriority() */
    static final int SET = 0, NOT_PERMITTED = 1, NOT_ALLOWED = 2, CANNOT = 3;
    /** A priority that cannot be told. */
    static final int UNKNOWN_PRIORITY = 100;

    private static final boolean PROC = Files.isReadable(Path.of("/proc/self/stat"));
    /** Linux's USER_HZ, the unit of /proc's times: 100 on every architecture with a JVM */
    private static final long TICK = 1_000_000 / 100;

    static List<HostFunction> functions() {
        List<ValType> none = List.of(), i32 = List.of(ValType.I32);
        return List.of(
            new HostFunction("rexxjvm", "process_group", i32, i32, (inst, a) -> new long[] { group((int) a[0]) }),
            new HostFunction("rexxjvm", "process_priority", none, i32, (inst, a) -> new long[] { priority() }),
            new HostFunction("rexxjvm", "process_set_priority", i32, i32,
                (inst, a) -> new long[] { setPriority((int) a[0]) }),
            new HostFunction("rexxjvm", "process_usage", i32, i32,
                (inst, a) -> new long[] { usage(inst.memory(), (int) a[0]) }),
            new HostFunction("rexxjvm", "process_umask", i32, i32, (inst, a) -> new long[] { umask(a[0] != 0) }));
    }

    /** Whether the current run is a server's, whose client is another process. */
    private static boolean served() {
        Run r = Run.current();
        return r != null && r.pid >= 0;
    }

    /** The group of a process; -1: it cannot be told (Windows has none). */
    static int group(int pid) {
        if (WinPath.WINDOWS) return -1;
        if (PROC) {
            String[] f = stat(Integer.toString(pid));
            return f == null ? -1 : Integer.parseInt(f[2]);
        }
        return ps("pgid=", pid, -1);
    }

    /** The nice value of this JVM; UNKNOWN_PRIORITY: it cannot be told. */
    static int priority() {
        if (WinPath.WINDOWS) return Win32.priority();
        if (PROC) {
            String[] f = stat("self");
            return f == null ? UNKNOWN_PRIORITY : Integer.parseInt(f[16]);
        }
        return ps("nice=", ProcessHandle.current().pid(), UNKNOWN_PRIORITY);
    }

    /**
     * Sets it. On Linux a nice value is a thread's, and renice -p sets one thread: all of
     * the JVM's are given (a new one takes its creator's).
     */
    static int setPriority(int nice) {
        if (served()) return CANNOT;
        if (WinPath.WINDOWS) return Win32.setPriority(nice);
        List<String> command = new ArrayList<>(List.of("renice", Integer.toString(nice), "-p"));
        if (PROC) {
            try (DirectoryStream<Path> tasks = Files.newDirectoryStream(Path.of("/proc/self/task"))) {
                for (Path t : tasks) command.add(t.getFileName().toString());
            } catch (IOException x) {
                return CANNOT;
            }
        } else {
            command.add(Long.toString(ProcessHandle.current().pid()));
        }
        String said = run(command);
        if (said == null) return CANNOT;
        // a thread that ended meanwhile is an error of renice's too: the value tells
        if (said.contains("Permission denied")) return NOT_ALLOWED;
        if (said.contains("not permitted")) return NOT_PERMITTED;
        return priority() == Math.max(-20, Math.min(PROC ? 19 : 20, nice)) ? SET : CANNOT;
    }

    /**
     * Five 64-bit numbers at out: the user and the system time in microseconds, the peak
     * of the resident memory (KB), the swaps and the signals, which Linux does not count
     * (its getrusage() gives 0). 1, or 0: they cannot be told.
     */
    static int usage(Memory m, int out) {
        long[] u = used();
        if (u == null) return 0;
        if (served()) {
            long[] times = Run.current().processorTimes();
            if (times == null) return 0;
            u[0] = times[0];
            u[1] = times[1];
        }
        for (int i = 0; i < 5; i++) m.writeLong(out + 8 * i, i < u.length ? u[i] : 0);
        return 1;
    }

    /** What this JVM has used: the user and the system time, the memory; null: unknown. */
    static long[] used() {
        if (WinPath.WINDOWS) return Win32.used();
        if (!PROC) return null;
        String[] f = stat("self");
        long peak = status("self", "VmHWM:", 10);
        if (f == null || peak < 0) return null;
        return new long[] { Long.parseLong(f[11]) * TICK, Long.parseLong(f[12]) * TICK, peak };
    }

    /** The umask of the process the program knows, or this JVM's (launcher); -1: it cannot be told. */
    static int umask(boolean launcher) {
        if (!PROC) return -1;
        return (int) status(!launcher && served() ? Long.toString(Run.current().pid) : "self", "Umask:", 8);
    }

    /**
     * /proc/PID/stat from its third field on (the second, the name in parentheses, may
     * have anything in it): [0] state, [2] group, [11] utime, [12] stime, [16] nice.
     */
    private static String[] stat(String pid) {
        try {
            String s = Files.readString(Path.of("/proc", pid, "stat"), StandardCharsets.ISO_8859_1);
            return s.substring(s.lastIndexOf(')') + 2).trim().split(" ");
        } catch (IOException x) {
            return null;
        }
    }

    /** A number of /proc/PID/status; -1 if it is not there. */
    private static long status(String pid, String name, int radix) {
        try {
            for (String line : Files.readAllLines(Path.of("/proc", pid, "status"), StandardCharsets.ISO_8859_1))
                if (line.startsWith(name)) return Long.parseLong(line.substring(name.length()).trim().split("\\s+")[0], radix);
        } catch (IOException | NumberFormatException x) {
            // not told
        }
        return -1;
    }

    /** A number that ps tells about a process. */
    static int ps(String field, long pid, int unknown) {
        String said = run(List.of("ps", "-o", field, "-p", Long.toString(pid)));
        try {
            return said == null ? unknown : Integer.parseInt(said.trim());
        } catch (NumberFormatException x) {
            return unknown;
        }
    }

    /** What a command of the system's says, in English; null if it could not be run. */
    private static String run(List<String> command) {
        ProcessBuilder pb = new ProcessBuilder(command).redirectErrorStream(true)
            .redirectInput(ProcessBuilder.Redirect.from(new File("/dev/null")));
        pb.environment().put("LC_ALL", "C");
        try {
            Process p = pb.start();
            ByteArrayOutputStream said = new ByteArrayOutputStream();
            p.getInputStream().transferTo(said);
            p.waitFor();
            return said.toString(StandardCharsets.ISO_8859_1);
        } catch (IOException x) {
            return null;
        } catch (InterruptedException x) {
            Thread.currentThread().interrupt();
            return null;
        }
    }
}
