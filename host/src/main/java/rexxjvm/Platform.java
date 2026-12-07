package rexxjvm;

/**
 * What ooRexx's JAVA platform (platform/java in the interpreter's tree) asks
 * the JVM instead of deciding it when it is compiled: the same module runs
 * on every system, so the system's rules are the JVM's to say.
 *
 * Today every answer is Unix's, on Windows too: there the interpreter still
 * sees a Unix file system (WinPath). They change together with the names of
 * files (docs/platform-java-paths-design.md, order 2).
 */
final class Platform {
    private Platform() {}

    /** The numbers are SysJavaHost.hpp's. */
    static final int DIRECTORY_SEPARATOR = 1, PATH_SEPARATOR = 2, LINE_END = 3;

    static String fact(int which) {
        switch (which) {
            case DIRECTORY_SEPARATOR: return "/";
            case PATH_SEPARATOR: return ":";
            case LINE_END: return "\n";
            default: return null;
        }
    }
}
