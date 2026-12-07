package rexxjvm;

import run.endive.runtime.HostFunction;
import run.endive.runtime.Memory;
import run.endive.wasm.types.ValType;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.attribute.BasicFileAttributes;
import java.util.List;

/**
 * The rules of file names, for ooRexx's JAVA platform (platform/java in the
 * interpreter's tree, SysFileSystem.cpp; docs/platform-java-paths-design.md):
 * what a name means is the host system's to say, and the same module runs on
 * every system, so the platform's C++ asks here and has no rule of its own.
 *
 * Today the rules are Unix's on every host (on Windows the interpreter still
 * sees a Unix file system: WinPath), and they are native ooRexx's on Unix to
 * the letter: these are ports of platform/unix's SysFileSystem.cpp, not
 * java.nio.file.Path's idea of a name (Path drops a final "/", say). Where
 * the two disagree, native ooRexx wins.
 *
 * Names are the module's bytes. The text functions work on them one char for
 * each byte (ISO-8859-1), so that a name that is not UTF-8 comes back as it
 * went in; a name is read as UTF-8 only to look at the file system.
 *
 * A function that answers with a name returns 0 for "no" and otherwise the
 * bytes the name needs, with its NUL; it is written only if it fits (the
 * caller makes room and asks again).
 */
final class Names {
    private Names() {}

    /** What a name is resolved against: the module's, not the JVM's. */
    static final class Context {
        final String cwd, home, user;

        Context(Memory m, int cwd, int home, int user) {
            this.cwd = text(m, cwd);
            this.home = text(m, home);
            this.user = text(m, user);
        }

        Context(String cwd, String home, String user) {
            this.cwd = cwd;
            this.home = home;
            this.user = user;
        }
    }

    /** names_qualify's modes */
    static final int QUALIFY = 0, TILDE = 1, NORMALIZE = 2;

    /** names_search's modes */
    static final int SEARCH_NAME = 0, SEARCH_PATH = 1, CHECK_FILE = 2;

    static List<HostFunction> functions() {
        List<ValType> i32 = List.of(ValType.I32);
        ValType I = ValType.I32;
        return List.of(
            // (name, mode, cwd, home, user, buf, size)
            new HostFunction("rexxjvm", "names_qualify", List.of(I, I, I, I, I, I, I), i32, (inst, a) -> {
                Memory m = inst.memory();
                Context c = new Context(m, (int) a[2], (int) a[3], (int) a[4]);
                String name = text(m, (int) a[0]), r;
                switch ((int) a[1]) {
                    case QUALIFY: r = canonicalize(name, c); break;
                    case TILDE: r = name == null || name.isEmpty() ? null : resolveTilde(name, c); break;
                    default: r = name == null ? null : normalize(name); break;
                }
                return answer(m, (int) a[5], (int) a[6], r);
            }),
            // (name, path, extension, mode, cwd, home, user, buf, size)
            new HostFunction("rexxjvm", "names_search", List.of(I, I, I, I, I, I, I, I, I), i32, (inst, a) -> {
                Memory m = inst.memory();
                Context c = new Context(m, (int) a[4], (int) a[5], (int) a[6]);
                String name = text(m, (int) a[0]), path = text(m, (int) a[1]), r;
                switch ((int) a[3]) {
                    case SEARCH_NAME: r = searchName(name, path, text(m, (int) a[2]), c); break;
                    case SEARCH_PATH: r = searchPath(name, path, c); break;
                    default: r = checkCurrentFile(name, c); break;
                }
                return answer(m, (int) a[7], (int) a[8], r);
            }),
            // (name)
            new HostFunction("rexxjvm", "names_case_sensitive", i32, i32,
                (inst, a) -> new long[] { caseSensitive(text(inst.memory(), (int) a[0])) ? 1 : 0 }),
            // (name)
            new HostFunction("rexxjvm", "names_hidden", i32, i32,
                (inst, a) -> new long[] { hidden(text(inst.memory(), (int) a[0])) ? 1 : 0 }),
            // (which, buf, size): the root number which, from 0; 0 when there are no more
            new HostFunction("rexxjvm", "names_root", List.of(I, I, I), i32, (inst, a) -> {
                String[] r = roots();
                int which = (int) a[0];
                return answer(inst.memory(), (int) a[1], (int) a[2], which >= 0 && which < r.length ? r[which] : null);
            }),
            // (TMPDIR or 0, buf, size)
            new HostFunction("rexxjvm", "names_temporary", List.of(I, I, I), i32, (inst, a) -> {
                Memory m = inst.memory();
                return answer(m, (int) a[1], (int) a[2], temporaryPath(text(m, (int) a[0])));
            }));
    }

    /** The module's string at p, a char for each byte; null for a null pointer. */
    static String text(Memory m, int p) {
        return p == 0 ? null : m.readCString(p, StandardCharsets.ISO_8859_1);
    }

    private static long[] answer(Memory m, int buf, int size, String s) {
        if (s == null) return new long[] { 0 };
        byte[] b = s.getBytes(StandardCharsets.ISO_8859_1);
        if (b.length + 1 <= size) {
            m.write(buf, b);
            m.writeByte(buf + b.length, (byte) 0);
        }
        return new long[] { b.length + 1 };
    }

    /** The file a name of the module stands for; null if the host cannot have such a name. */
    static Path file(String name) {
        try {
            return Paths.get(WinPath.toHost(
                new String(name.getBytes(StandardCharsets.ISO_8859_1), StandardCharsets.UTF_8)));
        } catch (RuntimeException x) {
            return null;
        }
    }

    /** As stat(): null if the name cannot be looked at (not there, a broken link, no access). */
    private static BasicFileAttributes attributes(String name) {
        Path p = file(name);
        if (p == null) return null;
        try {
            return Files.readAttributes(p, BasicFileAttributes.class);
        } catch (IOException | RuntimeException x) {
            return null;
        }
    }

    // ---- SysFileSystem::canonicalizeName, resolveTilde, normalizePathName ----

    /** The full name of a file: "~", the current directory, "." and ".."; null if the name is no name. */
    static String canonicalize(String name, Context c) {
        if (name == null || name.isEmpty()) return null;
        if (name.charAt(0) == '~') {
            String t = resolveTilde(name, c);
            if (t != null) name = t;     // if not, it is no name (normalize says so)
        } else if (name.charAt(0) != '/') {
            if (c.cwd == null) return null;
            name = c.cwd + "/" + name;
        }
        return normalize(name);
    }

    /**
     * "~" and "~/..." are the home directory (HOME); "~user" is that user's. There is
     * one user, the process's (compat/pwd.h: USER, or "wasi"; its directory HOME, or "/").
     */
    static String resolveTilde(String name, Context c) {
        if (name.length() == 1 || name.charAt(1) == '/') {
            return c.home == null ? null : c.home + name.substring(1);
        }
        int slash = name.indexOf('/');
        String user = slash < 0 ? name.substring(1) : name.substring(1, slash);
        if (!user.equals(c.user != null ? c.user : "wasi")) return null;
        return (c.home != null ? c.home : "/") + (slash < 0 ? "" : name.substring(slash));
    }

    /** An absolute name without "//", "/./" and "/../" (a final "/" stays); null if not absolute. */
    static String normalize(String name) {
        int n = name.length();
        if (n == 0 || name.charAt(0) != '/') return null;
        char[] r = new char[n + 2];
        int dest = 0, previousSlash = 0;
        r[0] = '/';
        for (int p = 0; p < n; p++) {
            char ch = name.charAt(p);
            char next = p + 1 < n ? name.charAt(p + 1) : 0;
            if (ch == '/') {
                // a slash not followed by a period: where a later ".." comes back to
                if (next != '.') previousSlash = dest;
                if (r[dest] == '/') continue;
                r[++dest] = ch;
            } else if (ch == '.' && r[dest] == '/') {
                if (next == 0 || next == '/') continue;          // "/." : nothing
                if (next == '.') {
                    char after = p + 2 < n ? name.charAt(p + 2) : 0;
                    if (after == 0 || after == '/') {            // "/..": back one directory
                        p++;
                        dest = previousSlash;
                        while (previousSlash > 0) {
                            if (r[--previousSlash] == '/') break;
                        }
                        continue;
                    }
                }
                r[++dest] = ch;
            } else {
                r[++dest] = ch;
            }
        }
        int length = dest + 1;
        // a final slash stays only if the name had one
        if (r[dest] == '/' && dest != 0 && name.charAt(n - 1) != '/') length = dest;
        return new String(r, 0, length);
    }

    // ---- SysFileSystem::searchName, searchPath, checkCurrentFile, hasDirectory ----

    /** Enough of a directory at the beginning not to be searched for along a path. */
    static boolean hasDirectory(String name) {
        return !name.isEmpty() && (name.charAt(0) == '~' || name.charAt(0) == '/');
    }

    /** A program by name: as given and in lower case, each with the extension, along the path. */
    static String searchName(String name, String path, String extension, Context c) {
        if (name == null) return null;
        String asIs = name, lower = lower(name);
        int iterations = asIs.equals(lower) ? 1 : 2;
        for (int i = 0; i < iterations; i++) {
            if (extension != null) asIs += extension;
            String r = hasDirectory(asIs) ? checkCurrentFile(asIs, c) : searchPath(asIs, path, c);
            if (r != null) return r;
            asIs = lower;
        }
        return null;
    }

    /** The full name, if it is a regular file. */
    static String checkCurrentFile(String name, Context c) {
        String r = canonicalize(name, c);
        if (r == null) return null;
        BasicFileAttributes b = attributes(r);
        return b != null && b.isRegularFile() ? r : null;
    }

    /** The first file of that name in the path's directories; what is there and is no regular file ends the search. */
    static String searchPath(String name, String path, Context c) {
        if (name == null) return null;
        if (hasDirectory(name)) return checkCurrentFile(name, c);
        if (path == null) return null;
        for (int p = 0; p < path.length(); ) {
            int q = path.indexOf(':', p);
            String directory = q < 0 ? path.substring(p) : path.substring(p, q);
            if (!directory.isEmpty()) {
                String r = canonicalize(directory.endsWith("/") ? directory + name : directory + "/" + name, c);
                if (r != null) {
                    BasicFileAttributes b = attributes(r);
                    if (b != null) return b.isRegularFile() ? r : null;
                }
            }
            if (q < 0) break;
            p = q + 1;
        }
        return null;
    }

    /** ASCII letters to lower case (the C locale's tolower()). */
    static String lower(String s) {
        char[] a = s.toCharArray();
        for (int i = 0; i < a.length; i++) {
            if (a[i] >= 'A' && a[i] <= 'Z') a[i] += 'a' - 'A';
        }
        return new String(a);
    }

    // ---- the rest ----

    /** Whether names differ by case where this name is (the whole file system for null). */
    static boolean caseSensitive(String name) {
        return true;
    }

    /** A file that exists and has a directory or a name beginning with a period in its path. */
    static boolean hidden(String name) {
        if (name == null || attributes(name) == null) return false;
        for (int i = name.length() - 1; i > 0; i--) {
            if (name.charAt(i) == '.' && name.charAt(i - 1) == '/') return true;
        }
        return false;
    }

    static String[] roots() {
        return new String[] { "/" };
    }

    /** The directory for temporary files: TMPDIR (the module's), or /tmp. */
    static String temporaryPath(String tmpdir) {
        return tmpdir != null ? tmpdir : "/tmp";
    }
}
