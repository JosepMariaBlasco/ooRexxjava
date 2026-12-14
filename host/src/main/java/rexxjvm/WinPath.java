package rexxjvm;

import java.io.File;
import java.util.Locale;

/**
 * Windows paths as WASI has them. WASI has no drives: on Windows, Run preopens each
 * drive's root as a directory of the module's file system, as in MSYS and Git Bash:
 * {@code C:\Users\x} is {@code /c/Users/x}. The interpreter itself has Windows names
 * (common/platform/java/SysFileCallsJava.cpp turns them into WASI's and back); the launcher meets WASI's
 * form only where a name reaches it through WASI: the paths of the host functions
 * (FileSys), a command's directory (Host) and PWD (Run). Elsewhere every method gives
 * its argument back.
 */
final class WinPath {
    static final boolean WINDOWS =
        System.getProperty("os.name", "").toLowerCase(Locale.ROOT).startsWith("windows");

    private WinPath() {}

    /** A drive's directory in the module: "C:\" is "/c". */
    static String drive(char letter) {
        return "/" + Character.toLowerCase(letter);
    }

    /** A host path in the module's form: C:\a\b is /c/a/b, a\b is a/b; UNC paths as //server/share. */
    static String toGuest(String host) {
        if (!WINDOWS || host == null) return host;
        String s = host.replace('\\', '/');
        if (s.length() >= 2 && s.charAt(1) == ':' && isLetter(s.charAt(0))) {
            String rest = s.substring(2);
            if (rest.isEmpty() || rest.equals("/")) return drive(s.charAt(0));
            return drive(s.charAt(0)) + (rest.startsWith("/") ? rest : "/" + rest);
        }
        return s;
    }

    /**
     * A path of the module's in the host's form: /c/a/b is C:\a\b, /c is C:\, a/b is a\b.
     * An absolute path outside the drives (/tmp) stays as it is: the host has none such,
     * and fails on it as the module would.
     */
    static String toHost(String guest) {
        if (!WINDOWS || guest == null) return guest;
        if (guest.length() >= 2 && guest.charAt(0) == '/' && isLetter(guest.charAt(1))
            && (guest.length() == 2 || guest.charAt(2) == '/')) {
            String rest = guest.length() > 3 ? guest.substring(3) : "";
            return Character.toUpperCase(guest.charAt(1)) + ":\\" + rest.replace('/', '\\');
        }
        if (guest.startsWith("//")) return guest.replace('/', '\\');      // UNC
        if (guest.startsWith("/")) return guest;
        return guest.replace('/', '\\');
    }

    private static boolean isLetter(char c) {
        return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z');
    }

    /** The drives to preopen, as root directories ("C:\", "D:\"). */
    static File[] roots() {
        File[] r = File.listRoots();
        return r == null ? new File[0] : r;
    }
}
