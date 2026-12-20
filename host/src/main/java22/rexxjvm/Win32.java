package rexxjvm;

import java.lang.foreign.Arena;
import java.lang.foreign.FunctionDescriptor;
import java.lang.foreign.Linker;
import java.lang.foreign.MemoryLayout;
import java.lang.foreign.MemorySegment;
import java.lang.foreign.SymbolLookup;
import java.lang.invoke.MethodHandle;
import java.nio.charset.StandardCharsets;

import static java.lang.foreign.ValueLayout.ADDRESS;
import static java.lang.foreign.ValueLayout.JAVA_INT;
import static java.lang.foreign.ValueLayout.JAVA_LONG;

/**
 * What only Windows' own functions tell, or do (kernel32): the version for Java 22 and
 * later, through {@code java.lang.foreign}, when the JVM grants native access
 * ({@link OsReservation#allowed}; the launchers do). Without it, as on older JVMs: it
 * cannot. Nothing here runs on another system.
 */
final class Win32 {
    private Win32() {}

    /** The classes of SysSetPriority() and the nice values of SysRexxUtilWindowsHost.cpp. */
    private static final int[][] CLASSES = {
        { 0x40, 19 }, { 0x20, 0 }, { 0x80, -14 }, { 0x100, -20 },   // idle, normal, high, real time
        { 0x4000, 10 }, { 0x8000, -7 } };                           // below and above normal: UNKNOWN

    private static MethodHandle function(String name, MemoryLayout result, MemoryLayout... args) {
        return Linker.nativeLinker().downcallHandle(
            SymbolLookup.libraryLookup("kernel32", Arena.global()).find(name).orElseThrow(),
            FunctionDescriptor.of(result, args));
    }

    private static MemorySegment process() throws Throwable {
        return (MemorySegment) function("GetCurrentProcess", ADDRESS).invokeExact();
    }

    static int priority() {
        if (!OsReservation.allowed()) return Processes.UNKNOWN_PRIORITY;
        try {
            int c = (int) function("GetPriorityClass", JAVA_INT, ADDRESS).invokeExact(process());
            for (int[] k : CLASSES) if (k[0] == c) return k[1];
        } catch (Throwable x) {
            // not told
        }
        return Processes.UNKNOWN_PRIORITY;
    }

    /**
     * Without the right to it Windows gives HIGH for REALTIME, and says that it did it:
     * so does native ooRexx.
     */
    static int setPriority(int nice) {
        if (!OsReservation.allowed()) return Processes.CANNOT;
        try {
            for (int[] k : CLASSES)
                if (k[1] == nice) {
                    int done = (int) function("SetPriorityClass", JAVA_INT, ADDRESS, JAVA_INT).invokeExact(process(), k[0]);
                    return done != 0 ? Processes.SET : Processes.NOT_ALLOWED;
                }
        } catch (Throwable x) {
            // it cannot
        }
        return Processes.CANNOT;
    }

    /** The user and the kernel time in microseconds, and the peak of the working set (KB). */
    static long[] used() {
        if (!OsReservation.allowed()) return null;
        try (Arena a = Arena.ofConfined()) {
            MemorySegment times = a.allocate(32, 8);                 // created, ended, kernel, user: FILETIMEs
            int ok = (int) function("GetProcessTimes", JAVA_INT, ADDRESS, ADDRESS, ADDRESS, ADDRESS, ADDRESS)
                .invokeExact(process(), times, times.asSlice(8), times.asSlice(16), times.asSlice(24));
            MemorySegment memory = a.allocate(72, 8);                // PROCESS_MEMORY_COUNTERS
            memory.set(JAVA_INT, 0, 72);
            int ok2 = (int) function("K32GetProcessMemoryInfo", JAVA_INT, ADDRESS, ADDRESS, JAVA_INT)
                .invokeExact(process(), memory, 72);
            if (ok == 0 || ok2 == 0) return null;
            return new long[] { times.get(JAVA_LONG, 24) / 10, times.get(JAVA_LONG, 16) / 10,
                                memory.get(JAVA_LONG, 8) / 1024 };
        } catch (Throwable x) {
            return null;
        }
    }

    private static MemorySegment handle(int fd) throws Throwable {
        // STD_INPUT_HANDLE -10, STD_OUTPUT_HANDLE -11, STD_ERROR_HANDLE -12
        return (MemorySegment) function("GetStdHandle", ADDRESS, JAVA_INT).invokeExact(-10 - fd);
    }

    /** The mode of a standard stream that is a console; -1 if it is none. */
    private static int mode(MemorySegment handle) throws Throwable {
        try (Arena a = Arena.ofConfined()) {
            MemorySegment mode = a.allocate(JAVA_INT);
            int ok = (int) function("GetConsoleMode", JAVA_INT, ADDRESS, ADDRESS).invokeExact(handle, mode);
            return ok == 0 ? -1 : mode.get(JAVA_INT, 0);
        }
    }

    /** Whether a standard stream of the process is a console: 1, 0; -1, it cannot tell. */
    static int console(int fd) {
        if (!OsReservation.allowed()) return -1;
        try {
            return mode(handle(fd)) == -1 ? 0 : 1;
        } catch (Throwable x) {
            return -1;
        }
    }

    /** A function of the C runtime native ooRexx uses (ucrtbase). */
    private static MethodHandle crt(String name, MemoryLayout... args) {
        return Linker.nativeLinker().downcallHandle(
            SymbolLookup.libraryLookup("ucrtbase", Arena.global()).find(name).orElseThrow(),
            FunctionDescriptor.of(JAVA_INT, args));
    }

    /** The second part of an extended key (an arrow, F1), for the next call; -1: none. */
    private static int second = -1;

    /**
     * The next key of the console, as native ooRexx's SysGetKey() has it, with the same
     * function, _getch(): Ctrl+C is the key '03'x, not a signal; an extended key is '00'x or
     * 'E0'x, and the next call gives the rest. It reads the console, whatever the standard
     * input is, and not what is left of a line read before. 255 if there is no console.
     * The caller holds Run.key.
     */
    static int readKey(Run run, boolean echo) {
        if (!OsReservation.allowed()) return Terminal.NO_WAY;
        try {
            MemorySegment input = handle(0);
            int before = mode(input);
            // put back if the JVM ends while it waits; _getch() does it when it does not
            if (before != -1) run.terminal = () -> {
                try {
                    int ok = (int) function("SetConsoleMode", JAVA_INT, ADDRESS, JAVA_INT).invokeExact(input, before);
                } catch (Throwable x) {
                    // as it is
                }
            };
            int key;
            try {
                synchronized (Win32.class) {
                    key = second;
                    second = -1;
                    if (key == -1) {
                        MethodHandle getch = crt("_getch");
                        key = (int) getch.invokeExact();
                        if (key == 0 || key == 0xE0) second = (int) getch.invokeExact();
                    }
                }
            } finally {
                run.terminal = null;
            }
            if (echo) {
                int c = (int) crt("_putch", JAVA_INT).invokeExact(key);
            }
            return key & 0xFF;
        } catch (Throwable x) {
            return Terminal.NO_WAY;
        }
    }

    /**
     * Windows' text for an error code, in the system's language; "" if it has none; null:
     * it cannot tell. Asked as native ooRexx does, whose text for a message with inserts
     * (34) is then FormatMessage's too.
     */
    static String errorText(int code) {
        if (!OsReservation.allowed()) return null;
        final int FROM_SYSTEM = 0x1000;
        try (Arena a = Arena.ofConfined()) {
            int size = 2048;
            MemorySegment text = a.allocate(2L * size, 2);
            int n = (int) function("FormatMessageW", JAVA_INT, JAVA_INT, ADDRESS, JAVA_INT, JAVA_INT, ADDRESS, JAVA_INT, ADDRESS)
                .invokeExact(FROM_SYSTEM, MemorySegment.NULL, code, 0, text, size, MemorySegment.NULL);
            byte[] b = text.asSlice(0, 2L * n).toArray(java.lang.foreign.ValueLayout.JAVA_BYTE);
            return new String(b, StandardCharsets.UTF_16LE);
        } catch (Throwable x) {
            return null;
        }
    }

    /**
     * Whether a named pipe exists, as native ooRexx asks since r14198, which does not connect
     * to it: WaitNamedPipe() times out if all its instances are taken. 1, 0; -1: it cannot tell.
     */
    static int pipe(String name) {
        if (!OsReservation.allowed()) return -1;
        final int ERROR_SEM_TIMEOUT = 121;
        try (Arena a = Arena.ofConfined()) {
            MemoryLayout state = Linker.Option.captureStateLayout();
            MethodHandle wait = Linker.nativeLinker().downcallHandle(
                SymbolLookup.libraryLookup("kernel32", Arena.global()).find("WaitNamedPipeW").orElseThrow(),
                FunctionDescriptor.of(JAVA_INT, ADDRESS, JAVA_INT), Linker.Option.captureCallState("GetLastError"));
            MemorySegment error = a.allocate(state);
            byte[] b = (name + "\0").getBytes(StandardCharsets.UTF_16LE);
            MemorySegment text = a.allocate(b.length, 2);
            MemorySegment.copy(b, 0, text, java.lang.foreign.ValueLayout.JAVA_BYTE, 0, b.length);
            int ok = (int) wait.invokeExact(error, text, 1);
            if (ok != 0) return 1;
            long at = state.byteOffset(MemoryLayout.PathElement.groupElement("GetLastError"));
            return error.get(JAVA_INT, at) == ERROR_SEM_TIMEOUT ? 1 : 0;
        } catch (Throwable x) {
            return -1;
        }
    }
}
