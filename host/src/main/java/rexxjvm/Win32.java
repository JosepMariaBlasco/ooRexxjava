package rexxjvm;

/**
 * What only Windows' own functions tell, or do: the version for Java 11 to 21, which
 * cannot call them, and says so. The jar carries another version of this class in
 * {@code META-INF/versions/22} (source: {@code src/main/java22}).
 */
final class Win32 {
    private Win32() {}

    static int priority() { return Processes.UNKNOWN_PRIORITY; }
    static int setPriority(int nice) { return Processes.CANNOT; }
    static long[] used() { return null; }
    static int console(int fd) { return -1; }
    static int readKey(Run run, boolean echo) { return Terminal.NO_WAY; }
    static String errorText(int code) { return null; }
    static int pipe(String name) { return -1; }
}
