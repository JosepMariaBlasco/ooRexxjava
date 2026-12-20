package rexxjvm;

import run.endive.runtime.HostFunction;
import run.endive.runtime.Memory;
import run.endive.wasm.types.ValType;
import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.channels.FileChannel;
import java.nio.channels.NonReadableChannelException;
import java.nio.channels.NonWritableChannelException;
import java.nio.file.OpenOption;
import java.nio.file.StandardOpenOption;
import java.util.Arrays;
import java.util.EnumSet;
import java.util.HashSet;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicInteger;
import java.nio.charset.StandardCharsets;
import java.nio.file.AccessDeniedException;
import java.nio.file.AccessMode;
import java.nio.file.AtomicMoveNotSupportedException;
import java.nio.file.DirectoryNotEmptyException;
import java.nio.file.FileAlreadyExistsException;
import java.nio.file.FileSystemException;
import java.nio.file.FileSystemLoopException;
import java.nio.file.Files;
import java.nio.file.InvalidPathException;
import java.nio.file.LinkOption;
import java.nio.file.NoSuchFileException;
import java.nio.file.NotDirectoryException;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.attribute.BasicFileAttributeView;
import java.nio.file.attribute.BasicFileAttributes;
import java.nio.file.attribute.DosFileAttributeView;
import java.nio.file.attribute.DosFileAttributes;
import java.nio.file.attribute.FileTime;
import java.nio.file.attribute.PosixFilePermission;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.TimeUnit;

/**
 * File system calls that WASI preview 1 cannot express, or that Chicory's WASI gets
 * wrong, for {@code common/platform/java/SysFileCallsJava.cpp} (which says why each one is here): stat and
 * lstat with mode, owner, group and signed times; access against the file's
 * permissions; chmod; setting the times. Paths are the host's, absolute.
 * Every function returns 0, or one of the error codes below (SysFileCallsJava.cpp maps them
 * to the module's errno values).
 */
final class FileSys {
    static final int ENOENT = 1, EACCES = 2, EEXIST = 3, ENOTDIR = 4, EISDIR = 5, ENOTEMPTY = 6,
        EXDEV = 7, ELOOP = 8, EPERM = 9, EROFS = 10, EINVAL = 11, ENAMETOOLONG = 12, EBUSY = 13,
        ENOTSUP = 14, EIO = 15, EBADF = 16;

    /** SysFileCallsJava.cpp's file types (an index into its table of S_IFxxx) */
    static final int T_REG = 1, T_DIR = 2, T_LNK = 3, T_CHR = 4, T_BLK = 5, T_FIFO = 6, T_SOCK = 7;

    private static final LinkOption[] FOLLOW = {};
    private static final LinkOption[] NOFOLLOW = { LinkOption.NOFOLLOW_LINKS };

    /** Whether the "unix" attribute view works here (not on every JVM's host). */
    private static volatile boolean unixView = true;

    private FileSys() {}

    static List<HostFunction> functions() {
        List<ValType> i32 = List.of(ValType.I32);
        return List.of(
            new HostFunction("rexxjvm", "file_stat", List.of(ValType.I32, ValType.I32, ValType.I32), i32,
                (inst, a) -> new long[] { stat(inst.memory(), (int) a[0], a[1] != 0, (int) a[2]) }),
            new HostFunction("rexxjvm", "file_access", List.of(ValType.I32, ValType.I32), i32,
                (inst, a) -> new long[] { access(path(inst.memory(), (int) a[0]), (int) a[1]) }),
            new HostFunction("rexxjvm", "file_chmod", List.of(ValType.I32, ValType.I32), i32,
                (inst, a) -> new long[] { chmod(path(inst.memory(), (int) a[0]), (int) a[1]) }),
            new HostFunction("rexxjvm", "file_real_path", List.of(ValType.I32, ValType.I32, ValType.I32), i32,
                (inst, a) -> new long[] { realPath(inst.memory(), path(inst.memory(), (int) a[0]), (int) a[1], (int) a[2], true) }),
            // the same for any file: realpath() on a Windows host
            new HostFunction("rexxjvm", "file_real_name", List.of(ValType.I32, ValType.I32, ValType.I32), i32,
                (inst, a) -> new long[] { realPath(inst.memory(), path(inst.memory(), (int) a[0]), (int) a[1], (int) a[2], false) }),
            // a Windows host's hidden attribute (orxWasmFileHidden()): 1, 0, -1 cannot tell
            new HostFunction("rexxjvm", "file_hidden", List.of(ValType.I32), i32,
                (inst, a) -> new long[] { hidden(path(inst.memory(), (int) a[0])) }),
            // a Windows host's attributes for SysFileTree (orxWasmFileAttributes(),
            // orxWasmSetFileAttributes()): ORX_WASM_ATTRIBUTE_* bits, -1 cannot tell;
            // to set, 1 set, 0 not, -1 cannot
            new HostFunction("rexxjvm", "file_attributes", List.of(ValType.I32), i32,
                (inst, a) -> new long[] { attributes(path(inst.memory(), (int) a[0])) }),
            new HostFunction("rexxjvm", "file_set_attributes", List.of(ValType.I32, ValType.I32), i32,
                (inst, a) -> new long[] { setAttributes(path(inst.memory(), (int) a[0]), (int) a[1]) }),
            // the last name as stored (orxWasmStoredName()): an 8.3 name's long name
            new HostFunction("rexxjvm", "file_stored_name", List.of(ValType.I32, ValType.I32, ValType.I32), i32,
                (inst, a) -> new long[] { storedName(inst.memory(), path(inst.memory(), (int) a[0]), (int) a[1], (int) a[2]) }),
            // a Windows host's case sensitivity of a directory (orxWasmCaseSensitive()):
            // 1, 0, -1 cannot tell
            new HostFunction("rexxjvm", "file_case_sensitive", List.of(ValType.I32), i32,
                (inst, a) -> new long[] { caseSensitive(path(inst.memory(), (int) a[0])) }),
            // whether two names are the same existing file (orxWasmSameFile()): 1, 0, -1
            new HostFunction("rexxjvm", "file_same", List.of(ValType.I32, ValType.I32), i32,
                (inst, a) -> new long[] { sameFile(path(inst.memory(), (int) a[0]), path(inst.memory(), (int) a[1])) }),
            new HostFunction("rexxjvm", "file_symlink", List.of(ValType.I32, ValType.I32), i32,
                (inst, a) -> new long[] { symlink(inst.memory().readCString((int) a[0], StandardCharsets.UTF_8),
                                                  path(inst.memory(), (int) a[1])) }),
            new HostFunction("rexxjvm", "file_set_times",
                List.of(ValType.I32, ValType.I32, ValType.I64, ValType.I64), i32,
                (inst, a) -> new long[] { setTimes(path(inst.memory(), (int) a[0]), (int) a[1], a[2], a[3]) }),
            // a Windows host's creation time of a file (orxWasmFileCreationTime()), in
            // seconds since the epoch, at a[1]: 1, 0 it cannot tell
            new HostFunction("rexxjvm", "file_creation_time", List.of(ValType.I32, ValType.I32), i32,
                (inst, a) -> new long[] { creationTime(inst.memory(), path(inst.memory(), (int) a[0]), (int) a[1]) }),
            // a Windows device (NUL, CON...): SysFileCallsJava.cpp's own descriptors
            new HostFunction("rexxjvm", "dev_open", List.of(ValType.I32, ValType.I32, ValType.I32), i32,
                (inst, a) -> new long[] { devOpen(inst.memory().readCString((int) a[0], StandardCharsets.UTF_8),
                                                  a[1] != 0, a[2] != 0) }),
            new HostFunction("rexxjvm", "dev_read", List.of(ValType.I32, ValType.I32, ValType.I32), i32,
                (inst, a) -> new long[] { devRead(inst.memory(), (int) a[0], (int) a[1], (int) a[2]) }),
            new HostFunction("rexxjvm", "dev_write", List.of(ValType.I32, ValType.I32, ValType.I32), i32,
                (inst, a) -> new long[] { devWrite(inst.memory(), (int) a[0], (int) a[1], (int) a[2]) }),
            new HostFunction("rexxjvm", "dev_close", List.of(ValType.I32), i32,
                (inst, a) -> new long[] { devClose((int) a[0]) }),
            // a stream's file with a sharing mode, on a Windows host (orxWasmOpen()):
            // read, write and close as a device's, above
            new HostFunction("rexxjvm", "file_open", List.of(ValType.I32, ValType.I32, ValType.I32), i32,
                (inst, a) -> new long[] { fileOpen(path(inst.memory(), (int) a[0]), (int) a[1], (int) a[2]) }),
            new HostFunction("rexxjvm", "file_seek", List.of(ValType.I32, ValType.I64, ValType.I32), List.of(ValType.I64),
                (inst, a) -> new long[] { fileSeek((int) a[0], a[1], (int) a[2]) }),
            new HostFunction("rexxjvm", "file_fstat", List.of(ValType.I32, ValType.I32), i32,
                (inst, a) -> new long[] { fileFstat(inst.memory(), (int) a[0], (int) a[1]) }));
    }

    /*
     * Windows' devices (NUL, CON, COM1...). java.nio opens one by its bare name (or any
     * path that ends in it) and reads and writes it, but cannot read its attributes, which
     * Endive's path_open asks for first: SysFileCallsJava.cpp opens them here instead, by the
     * device's bare name, and keeps the handle as a descriptor of its own.
     */
    private static final Map<Integer, FileChannel> DEVICES = new ConcurrentHashMap<>();
    /** the path of each handle in DEVICES that is a file (fileOpen), for fstat */
    private static final Map<Integer, Path> FILES = new ConcurrentHashMap<>();
    private static final AtomicInteger NEXT_DEVICE = new AtomicInteger();

    /** A handle (0 or more) of the device, or minus an error code. */
    static int devOpen(String name, boolean read, boolean write) {
        Set<StandardOpenOption> options = EnumSet.noneOf(StandardOpenOption.class);
        if (read) options.add(StandardOpenOption.READ);
        if (write) options.add(StandardOpenOption.WRITE);
        try {
            return own(FileChannel.open(Paths.get(name), options), null);
        } catch (InvalidPathException x) {
            return -ENOENT;
        } catch (IOException | UnsupportedOperationException x) {
            return -error(x);
        }
    }

    /** The bytes read into buf (0 at the end), or minus an error code. */
    static int devRead(Memory m, int h, int buf, int len) {
        FileChannel c = DEVICES.get(h);
        if (c == null) return -EINVAL;
        try {
            ByteBuffer b = ByteBuffer.allocate(Math.max(0, len));
            int n = c.read(b);
            if (n <= 0) return 0;
            m.write(buf, Arrays.copyOf(b.array(), n));
            return n;
        } catch (NonReadableChannelException x) {
            return -EBADF;
        } catch (IOException x) {
            return -error(x);
        }
    }

    /** The bytes written, or minus an error code. */
    static int devWrite(Memory m, int h, int buf, int len) {
        FileChannel c = DEVICES.get(h);
        if (c == null) return -EINVAL;
        try {
            ByteBuffer b = ByteBuffer.wrap(m.readBytes(buf, Math.max(0, len)));
            int n = 0;
            while (b.hasRemaining()) n += c.write(b);
            return n;
        } catch (NonWritableChannelException x) {
            return -EBADF;
        } catch (IOException x) {
            return -error(x);
        }
    }

    /**
     * A handle for c (p: the file's path, for fstat; null for a device). The current run
     * owns it: Run.end() closes it if the run ends first, as the end of a process would
     * (WASI's descriptors are closed there by wasi.close(); these are not WASI's).
     */
    private static int own(FileChannel c, Path p) {
        int h = NEXT_DEVICE.getAndIncrement() & 0x3fffffff;
        if (p != null) FILES.put(h, p);
        DEVICES.put(h, c);
        Run r = Run.current();
        if (r != null) r.files.add(h);
        return h;
    }

    static int devClose(int h) {
        Run r = Run.current();
        if (r != null) r.files.remove(h);
        FILES.remove(h);
        FileChannel c = DEVICES.remove(h);
        if (c == null) return EINVAL;
        try {
            c.close();
            return 0;
        } catch (IOException x) {
            return error(x);
        }
    }

    /*
     * A stream's file on a Windows host, with the sharing mode native ooRexx gives it
     * (orxWasmOpen(), SysFileCallsJava.cpp): java.nio's NOSHARE_READ and NOSHARE_WRITE follow
     * Win32's sharing rules exactly (tests/probe/sharing).
     */
    static final int O_READ = 1, O_WRITE = 2, O_CREAT = 4, O_EXCL = 8, O_TRUNC = 16;
    static final int NOSHARE_READ = 1, NOSHARE_WRITE = 2;

    /*
     * Windows' named pipes, \\.\pipe\name or \\server\pipe\name. To ask Windows for the
     * attributes or the real name of one is to open it: a connection, which uses up the instance
     * its server is waiting on, and the stream's own open may then find none. So a pipe is opened
     * only when its stream is; whether it exists is asked with WaitNamedPipe(), or looked up in the
     * list of all pipes. As native ooRexx since r14198 (SysFileSystem::isNamedPipe(), platform/windows).
     */
    static boolean isPipe(Path p) {
        if (!WinPath.WINDOWS || p == null) return false;
        return pipeName(p.toString()) > 0;
    }

    /** Where the pipe's name begins in a Windows name; 0 if it is no pipe's. */
    static int pipeName(String s) {
        if (!s.startsWith("\\\\")) return 0;
        int server = s.indexOf('\\', 2);
        return server > 2 && s.regionMatches(true, server, "\\pipe\\", 0, 6) && s.length() > server + 6 ? server + 6 : 0;
    }

    private static boolean pipeExists(Path p) {
        String s = p.toString();
        int there = Win32.pipe(s);
        if (there >= 0) return there == 1;
        // before Java 22: this computer's pipes, listed (tests/probe/pipes), which does not
        // connect to any; another computer's are not listed
        try (java.nio.file.DirectoryStream<Path> all = Files.newDirectoryStream(Paths.get(s.substring(0, pipeName(s))))) {
            for (Path one : all) if (one.toString().equalsIgnoreCase(s)) return true;
        } catch (IOException | RuntimeException x) {
            // DirectoryIteratorException too: not listed
        }
        return false;
    }

    private static int openPipe(Path p, int flags) {
        Set<OpenOption> options = new HashSet<>();
        if ((flags & O_READ) != 0) options.add(StandardOpenOption.READ);
        if ((flags & O_WRITE) != 0) options.add(StandardOpenOption.WRITE);
        try {
            return own(FileChannel.open(p, options), p);
        } catch (IOException | UnsupportedOperationException x) {
            int e = error(x);
            // all its instances are taken (ERROR_PIPE_BUSY): Windows' C library has no
            // errno for it, and gives EINVAL
            return -(e == EIO ? EINVAL : e);
        }
    }

    /** A handle (0 or more) of the file, or minus an error code. */
    static int fileOpen(Path p, int flags, int share) {
        if (p == null) return -ENOENT;
        if (isPipe(p)) return openPipe(p, flags);
        Set<OpenOption> options = new HashSet<>();
        boolean write = (flags & O_WRITE) != 0;
        if ((flags & O_READ) != 0) options.add(StandardOpenOption.READ);
        if (write) options.add(StandardOpenOption.WRITE);
        if ((flags & O_CREAT) != 0)
            options.add((flags & O_EXCL) != 0 ? StandardOpenOption.CREATE_NEW : StandardOpenOption.CREATE);
        if ((flags & O_TRUNC) != 0 && write) options.add(StandardOpenOption.TRUNCATE_EXISTING);
        Sharing.add(options, (share & NOSHARE_READ) != 0, (share & NOSHARE_WRITE) != 0);
        try {
            return own(FileChannel.open(p, options), p);
        } catch (IOException | UnsupportedOperationException x) {
            int e = error(x);
            // a sharing (or lock) violation is a FileSystemException of its own, with
            // the system's message in the system's language: EACCES, as Windows' C
            // library gives for ERROR_SHARING_VIOLATION
            if (e == EIO && x instanceof FileSystemException && Files.exists(p)) e = EACCES;
            return -e;
        }
    }

    /** ExtendedOpenOption is the JDK's (jdk.unsupported): without it, no sharing mode. */
    private static final class Sharing {
        static void add(Set<OpenOption> options, boolean read, boolean write) {
            try {
                // Windows' C library, native ooRexx's, never shares the deletion (or renaming)
                // of an open file; java.nio does
                options.add(com.sun.nio.file.ExtendedOpenOption.NOSHARE_DELETE);
                if (read) options.add(com.sun.nio.file.ExtendedOpenOption.NOSHARE_READ);
                if (write) options.add(com.sun.nio.file.ExtendedOpenOption.NOSHARE_WRITE);
            } catch (LinkageError x) {
                // another JVM's library: the file is shared, as WASI opens it
            }
        }
    }

    /** The new position, or minus an error code; whence 0, 1, 2: SEEK_SET, CUR, END. */
    static long fileSeek(int h, long offset, int whence) {
        FileChannel c = DEVICES.get(h);
        if (c == null) return -EBADF;
        if (isPipe(FILES.get(h))) return 0;                // as a device
        try {
            long base = whence == 0 ? 0 : whence == 1 ? c.position() : c.size();
            long position = base + offset;
            if (position < 0) return -EINVAL;
            c.position(position);
            return position;
        } catch (IOException x) {
            return -error(x);
        }
    }

    /** fstat of a file of fileOpen's: its attributes by name, its size by the channel. */
    static int fileFstat(Memory m, int h, int out) {
        FileChannel c = DEVICES.get(h);
        Path p = FILES.get(h);
        if (c == null || p == null) return EBADF;
        long[] f = new long[F_COUNT];
        if (isPipe(p)) {
            f[F_TYPE] = T_FIFO;
            f[F_NLINK] = 1;
            for (int i = 0; i < F_COUNT; i++) m.writeLong(out + 8 * i, f[i]);
            return 0;
        }
        if (stat(p, true, f) != 0) {
            Arrays.fill(f, 0);
            f[F_TYPE] = T_REG;
            f[F_NLINK] = 1;
        }
        try {
            f[F_SIZE] = c.size();
        } catch (IOException x) {
            return error(x);
        }
        for (int i = 0; i < F_COUNT; i++) m.writeLong(out + 8 * i, f[i]);
        return 0;
    }

    private static int creationTime(Memory m, Path p, int out) {
        if (p == null || isPipe(p)) return 0;
        try {
            BasicFileAttributes b = Files.readAttributes(p, BasicFileAttributes.class);
            m.writeLong(out, Math.floorDiv(b.creationTime().toMillis(), 1000L));
            return 1;
        } catch (IOException | UnsupportedOperationException x) {
            return 0;
        }
    }

    /** The path at p, or null if the host cannot have it. */
    static Path path(Memory m, int p) {
        try {
            return Paths.get(WinPath.toHost(m.readCString(p, StandardCharsets.UTF_8)));
        } catch (InvalidPathException x) {
            return null;
        }
    }

    // SysFileCallsJava.cpp's out[]
    static final int F_TYPE = 0, F_MODE = 1, F_UID = 2, F_GID = 3, F_SIZE = 4, F_ATIME = 5, F_MTIME = 6,
        F_CTIME = 7, F_INO = 8, F_DEV = 9, F_NLINK = 10, F_RDEV = 11, F_COUNT = 12;

    static int stat(Memory m, int pathP, boolean follow, int out) {
        Path p = path(m, pathP);
        if (p == null) return ENOENT;
        long[] f = new long[F_COUNT];
        int rc = stat(p, follow, f);
        if (rc != 0) return rc;
        for (int i = 0; i < F_COUNT; i++) m.writeLong(out + 8 * i, f[i]);
        return 0;
    }

    /** The file's attributes in f (SysFileCallsJava.cpp's out[]): 0, or an error code. */
    static int stat(Path p, boolean follow, long[] f) {
        if (isPipe(p)) {                                   // by its name, a file that exists, as natively
            if (!pipeExists(p)) return ENOENT;
            f[F_TYPE] = T_REG;
            f[F_MODE] = 0666;
            f[F_NLINK] = 1;
            return 0;
        }
        LinkOption[] lo = follow ? FOLLOW : NOFOLLOW;
        try {
            BasicFileAttributes b = Files.readAttributes(p, BasicFileAttributes.class, lo);
            f[F_TYPE] = b.isRegularFile() ? T_REG : b.isDirectory() ? T_DIR : b.isSymbolicLink() ? T_LNK : 0;
            if (!follow && WinPath.WINDOWS && b.isOther() && hasAttributes(p, REPARSE_POINT)) f[F_TYPE] = T_LNK;
            f[F_SIZE] = b.size();
            f[F_ATIME] = nanos(b.lastAccessTime());
            f[F_MTIME] = nanos(b.lastModifiedTime());
            f[F_CTIME] = f[F_MTIME];
            f[F_NLINK] = 1;
            Map<String, Object> u = unixView ? unix(p, lo) : null;
            if (u != null) {
                int mode = ((Number) u.get("mode")).intValue();
                f[F_MODE] = mode & 07777;
                f[F_TYPE] = type(mode);
                f[F_UID] = ((Number) u.get("uid")).longValue();
                f[F_GID] = ((Number) u.get("gid")).longValue();
                f[F_INO] = ((Number) u.get("ino")).longValue();
                f[F_DEV] = ((Number) u.get("dev")).longValue();
                f[F_RDEV] = ((Number) u.get("rdev")).longValue();
                f[F_NLINK] = ((Number) u.get("nlink")).longValue();
                f[F_CTIME] = nanos((FileTime) u.get("ctime"));
            } else {
                f[F_MODE] = posixMode(p, lo, b);
                f[F_INO] = inode(p, b);
            }
        } catch (IOException | RuntimeException x) {
            // on Windows a link to a directory is a directory itself, also when what it
            // names does not exist (GetFileAttributes() does not follow it)
            if (follow && WinPath.WINDOWS && hasAttributes(p, REPARSE_POINT | DIRECTORY)) {
                int rc = stat(p, false, f);
                if (rc == 0) f[F_TYPE] = T_DIR;
                return rc;
            }
            int e = error(x);
            return follow && e == ENOENT && WinPath.WINDOWS && linkToNoDirectory(p) ? ENOTDIR : e;
        }
        return 0;
    }

    /**
     * Whether a broken link names a file in a directory that does not exist: Windows' error
     * is then ERROR_PATH_NOT_FOUND (3), which trunk's SysFileSystemWindowsHost.cpp gives for
     * ENOTDIR, and not ERROR_FILE_NOT_FOUND (2). java.nio throws the same for both.
     */
    private static boolean linkToNoDirectory(Path p) {
        try {
            int links = 0;
            for (; Files.isSymbolicLink(p); links++) {
                if (links == 63) return false;                    // Windows' limit
                p = p.toAbsolutePath().resolveSibling(Files.readSymbolicLink(p));
            }
            return links > 0 && p.getParent() != null && !Files.isDirectory(p.getParent());
        } catch (IOException | RuntimeException x) {
            return false;
        }
    }

    // Win32's FILE_ATTRIBUTE_*
    private static final int DIRECTORY = 0x10, REPARSE_POINT = 0x400;

    /**
     * Whether a Windows name, not what it links to, has all these attributes. A reparse
     * point is what native ooRexx calls a link (SysFileSystem::isLink(), platform/windows):
     * a junction too, which java.nio takes for a directory that is also "other".
     */
    private static boolean hasAttributes(Path p, int attributes) {
        try {
            Object a = Files.getAttribute(p, "dos:attributes", NOFOLLOW);
            return a instanceof Integer && ((Integer) a & attributes) == attributes;
        } catch (IOException | RuntimeException x) {
            return false;
        }
    }

    /**
     * An inode where the file system has no "unix" view (Windows): the file key if it is
     * a number, else a 64-bit FNV-1a hash of the real path, never 0 (as Endive's
     * inodeFromPath, endive#282): 0 for every file made them all the same file.
     */
    static long inode(Path p, BasicFileAttributes b) {
        Object k = b.fileKey();
        if (k instanceof Number && ((Number) k).longValue() != 0) return ((Number) k).longValue();
        String s;
        try {
            s = p.toRealPath().toString();
        } catch (IOException | RuntimeException x) {
            s = p.toAbsolutePath().normalize().toString();
        }
        long h = 0xcbf29ce484222325L;
        for (int i = 0; i < s.length(); i++) {
            h ^= s.charAt(i);
            h *= 0x100000001b3L;
        }
        h &= Long.MAX_VALUE;
        return h == 0 ? 1 : h;
    }

    private static Map<String, Object> unix(Path p, LinkOption[] lo) throws IOException {
        try {
            return Files.readAttributes(p, "unix:mode,uid,gid,ino,dev,rdev,nlink,ctime", lo);
        } catch (UnsupportedOperationException | IllegalArgumentException x) {
            unixView = false;
            return null;
        }
    }

    /** The type in an st_mode (S_IFMT), as SysFileCallsJava.cpp's index. */
    static int type(int mode) {
        switch (mode & 0170000) {
            case 0100000: return T_REG;
            case 0040000: return T_DIR;
            case 0120000: return T_LNK;
            case 0020000: return T_CHR;
            case 0060000: return T_BLK;
            case 0010000: return T_FIFO;
            case 0140000: return T_SOCK;
            default: return 0;
        }
    }

    /** Without the unix view: the POSIX permissions, if there are any; else what access says. */
    private static long posixMode(Path p, LinkOption[] lo, BasicFileAttributes b) {
        try {
            Set<PosixFilePermission> s = Files.getPosixFilePermissions(p, lo);
            long mode = 0;
            for (PosixFilePermission x : s) mode |= 0400 >> x.ordinal();   // OWNER_READ is 0400 ... OTHERS_EXECUTE 01
            return mode;
        } catch (UnsupportedOperationException | IOException x) {
            long mode = 0;
            if (Files.isReadable(p)) mode |= 0444;
            if (Files.isWritable(p)) mode |= 0200;
            if (b.isDirectory() || Files.isExecutable(p)) mode |= 0111;
            return mode;
        }
    }

    static long nanos(FileTime t) {
        return t == null ? 0 : t.to(TimeUnit.NANOSECONDS);
    }

    // access()'s modes (unistd.h): R_OK 4, W_OK 2, X_OK 1; 0 is F_OK
    static int access(Path p, int mode) {
        if (p == null) return ENOENT;
        if (isPipe(p)) return !pipeExists(p) ? ENOENT : (mode & 1) != 0 ? EACCES : 0;
        List<AccessMode> l = new ArrayList<>();
        if ((mode & 4) != 0) l.add(AccessMode.READ);
        if ((mode & 2) != 0 && !WinPath.WINDOWS) l.add(AccessMode.WRITE);
        if ((mode & 1) != 0) l.add(AccessMode.EXECUTE);
        try {
            // Windows, writing: the read-only attribute alone, of a link itself, as libuv's
            // access() and as platform/hosted takes it (r14125): a directory's canWrite, and a
            // file without permission to write that SysFileDelete deletes, as natively
            if ((mode & 2) != 0 && WinPath.WINDOWS) {
                if (Files.readAttributes(p, DosFileAttributes.class, LinkOption.NOFOLLOW_LINKS).isReadOnly()) return EACCES;
                if (l.isEmpty()) return 0;
            }
            p.getFileSystem().provider().checkAccess(p, l.toArray(new AccessMode[0]));
            return 0;
        } catch (IOException | RuntimeException x) {
            return error(x);
        }
    }

    static int chmod(Path p, int mode) {
        if (p == null) return ENOENT;
        try {
            if (unixView) {
                try {
                    Files.setAttribute(p, "unix:mode", mode);
                    return 0;
                } catch (UnsupportedOperationException | IllegalArgumentException x) {
                    unixView = false;
                }
            }
            Set<PosixFilePermission> s = java.util.EnumSet.noneOf(PosixFilePermission.class);
            for (PosixFilePermission x : PosixFilePermission.values()) {
                if ((mode & (0400 >> x.ordinal())) != 0) s.add(x);
            }
            Files.setPosixFilePermissions(p, s);
            return 0;
        } catch (UnsupportedOperationException x) {
            // no POSIX permissions here: what DOS attributes can say, the write bit
            try {
                // a link's own, as SetFileAttributes()
                Files.getFileAttributeView(p, DosFileAttributeView.class, LinkOption.NOFOLLOW_LINKS).setReadOnly((mode & 0222) == 0);
                return 0;
            } catch (IOException | RuntimeException y) {
                return ENOTSUP;
            }
        } catch (IOException | RuntimeException x) {
            return error(x);
        }
    }

    /** The real path (symbolic links, "." and ".." resolved) of a directory, as chdir() sets it. */
    static int realPath(Memory m, Path p, int buf, int size, boolean directory) {
        if (p == null) return ENOENT;
        try {
            if (isPipe(p)) {                               // it has no other name
                return !pipeExists(p) ? ENOENT : directory ? ENOTDIR
                    : Host.put(m, buf, size, WinPath.toGuest(p.toString())) == 1 ? 0 : ENAMETOOLONG;
            }
            Path r = p.toRealPath();
            if (directory && !Files.isDirectory(r)) return ENOTDIR;
            return Host.put(m, buf, size, WinPath.toGuest(r.toString())) == 1 ? 0 : ENAMETOOLONG;
        } catch (IOException | RuntimeException x) {
            return error(x);
        }
    }

    /** The DOS hidden attribute of a file (its own, not a link's target): 1, 0, or -1 if unknown. */
    static int hidden(Path p) {
        if (p == null || isPipe(p)) return -1;
        try {
            return (Boolean) Files.getAttribute(p, "dos:hidden", NOFOLLOW) ? 1 : 0;
        } catch (IOException | RuntimeException x) {
            return -1;
        }
    }

    /** SysWasmHost.hpp's ORX_WASM_ATTRIBUTE_* bits. */
    static final int A_ARCHIVE = 1, A_HIDDEN = 2, A_READONLY = 4, A_SYSTEM = 8;

    /**
     * A Windows host's archive, hidden, read-only and system attributes of an existing
     * file, as SysFileTree shows them (DosFileAttributes); -1 if they cannot be told.
     * Links are not followed: native ooRexx lists a link's own (FindFirstFile).
     */
    static int attributes(Path p) {
        if (p == null || isPipe(p)) return -1;
        try {
            DosFileAttributes d = Files.readAttributes(p, DosFileAttributes.class, NOFOLLOW);
            return (d.isArchive() ? A_ARCHIVE : 0) | (d.isHidden() ? A_HIDDEN : 0)
                 | (d.isReadOnly() ? A_READONLY : 0) | (d.isSystem() ? A_SYSTEM : 0);
        } catch (IOException | RuntimeException x) {
            return -1;
        }
    }

    /**
     * Sets them (SysFileTree's new mask): 1 set; 0 not, the file keeps what it had, as
     * natively when SetFileAttributes fails; -1 if the file system has no such attributes.
     */
    static int setAttributes(Path p, int a) {
        if (p == null) return 0;
        DosFileAttributeView v = Files.getFileAttributeView(p, DosFileAttributeView.class, NOFOLLOW);
        if (v == null) return -1;
        try {
            v.setArchive((a & A_ARCHIVE) != 0);
            v.setHidden((a & A_HIDDEN) != 0);
            v.setReadOnly((a & A_READONLY) != 0);
            v.setSystem((a & A_SYSTEM) != 0);
            return 1;
        } catch (UnsupportedOperationException x) {
            return -1;
        } catch (IOException | RuntimeException x) {
            return 0;
        }
    }

    /**
     * The last name of an existing file as the file system stores it, without its
     * directory: the case it was made with, the long name of an 8.3 name. Links are not
     * followed, so a link's own name is given, not its target's.
     */
    static int storedName(Memory m, Path p, int buf, int size) {
        if (p == null) return ENOENT;
        try {
            Path name = p.toRealPath(NOFOLLOW).getFileName();
            if (name == null) return ENOENT;
            return Host.put(m, buf, size, name.toString()) == 1 ? 0 : ENAMETOOLONG;
        } catch (IOException | RuntimeException x) {
            return error(x);
        }
    }

    /**
     * Whether a Windows directory tells names apart by case (a directory made case-sensitive
     * with fsutil file setCaseSensitiveInfo, or WSL's): the directory of p, else the nearest
     * one above it that exists. As oorexxwasm's Node host does it: a name of the directory
     * with ASCII letters, the case of those swapped; if the directory lists that too, or it is
     * not there, the directory tells them apart; if it is there, it is the same name. A
     * directory with no such name: fsutil file queryCaseSensitiveInfo, whose message (in the
     * system's language) is compared, the directory's name taken out, with the one for the
     * Windows directory, which does not. 1, 0, or -1 when there is no answer.
     */
    static int caseSensitive(Path p) {
        if (p == null) return -1;
        try {
            Path dir = p.toAbsolutePath().normalize();
            while (!Files.isDirectory(dir)) {
                dir = dir.getParent();
                if (dir == null) return -1;
            }
            Set<String> listed = new HashSet<>();
            try (var names = Files.newDirectoryStream(dir)) {
                for (Path n : names) listed.add(n.getFileName().toString());
            }
            for (String name : listed) {
                String other = swapCase(name);
                if (other.equals(name)) continue;
                if (listed.contains(other)) return 1;
                try {
                    Files.readAttributes(dir.resolve(other), BasicFileAttributes.class, NOFOLLOW);
                    return 0;
                } catch (NoSuchFileException x) {
                    return 1;
                } catch (IOException | RuntimeException x) {
                    // another name may answer
                }
            }
            String reference = caseReference();
            String message = caseQuery(dir.toString());
            if (reference == null || message == null) return -1;
            return message.equals(reference) ? 0 : 1;
        } catch (IOException | RuntimeException x) {
            return -1;
        }
    }

    private static String swapCase(String s) {
        StringBuilder b = new StringBuilder(s.length());
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            b.append(c >= 'a' && c <= 'z' ? (char) (c - 32) : c >= 'A' && c <= 'Z' ? (char) (c + 32) : c);
        }
        return b.toString();
    }

    /** fsutil's message about the Windows directory (case-insensitive), computed once. */
    private static volatile String caseReference;
    private static volatile boolean caseReferenceDone;

    private static String caseReference() {
        if (!caseReferenceDone) {
            String root = System.getenv("SystemRoot");
            if (root == null) root = System.getenv("windir");
            if (root == null) root = "C:\\Windows";
            caseReference = Files.isDirectory(Paths.get(root)) ? caseQuery(Paths.get(root).toAbsolutePath().toString()) : null;
            caseReferenceDone = true;
        }
        return caseReference;
    }

    /** fsutil file queryCaseSensitiveInfo DIR's message, without DIR's name; null if none. */
    private static String caseQuery(String dir) {
        String out = fsutil("file", "queryCaseSensitiveInfo", dir);
        if (out == null) return null;
        int at = out.toLowerCase().indexOf(dir.toLowerCase());
        return at < 0 ? null : out.substring(0, at) + out.substring(at + dir.length());
    }

    /** fsutil.exe's standard output, trimmed; null if it cannot run. Needs no administrator. */
    private static String fsutil(String... args) {
        try {
            List<String> command = new ArrayList<>();
            command.add("fsutil.exe");
            command.addAll(Arrays.asList(args));
            Process process = new ProcessBuilder(command).redirectErrorStream(false)
                .redirectInput(ProcessBuilder.Redirect.PIPE).start();
            process.getOutputStream().close();
            process.getErrorStream().close();
            String out = new String(process.getInputStream().readAllBytes());
            process.waitFor();
            return out.trim();
        } catch (IOException x) {
            return null;
        } catch (InterruptedException x) {
            Thread.currentThread().interrupt();
            return null;
        }
    }

    /**
     * Whether two Windows names are the same existing file, as oorexxwasm's Node host does
     * it: the volume and the file's index (Files.isSameFile: 64 bits); two that match are the
     * same file on NTFS, but ReFS's identifiers have 128 bits, so when the names differ,
     * fsutil file queryFileID is asked for those. 1, 0 (or one does not exist), -1 no answer.
     */
    static int sameFile(Path a, Path b) {
        if (a == null || b == null) return -1;
        try {
            Path file1 = a.toAbsolutePath().normalize(), file2 = b.toAbsolutePath().normalize();
            if (!Files.exists(file1) || !Files.exists(file2)) return 0;
            if (!Files.isSameFile(file1, file2)) return 0;
            if (file1.toString().equals(file2.toString())) return 1;
            String id1 = fileId(file1.toString()), id2 = fileId(file2.toString());
            if (id1 != null && id2 != null) return id1.equals(id2) ? 1 : 0;
            return 1;
        } catch (IOException | RuntimeException x) {
            return -1;
        }
    }

    /** fsutil file queryFileID's 128-bit identifier, in lower case; null if none. */
    private static String fileId(String file) {
        String out = fsutil("file", "queryFileID", file);
        if (out == null) return null;
        java.util.regex.Matcher m = java.util.regex.Pattern.compile("0x[0-9A-Fa-f]{32}").matcher(out);
        return m.find() ? m.group().toLowerCase() : null;
    }

    /** symlink(2): the target is stored as given, relative or absolute. */
    static int symlink(String target, Path link) {
        if (link == null) return ENOENT;
        try {
            Files.createSymbolicLink(link, Paths.get(WinPath.toHost(target)));
            return 0;
        } catch (InvalidPathException x) {
            return EINVAL;
        } catch (IOException | RuntimeException x) {
            return error(x);
        }
    }

    /** flags: 1 the access time, 2 the modification time; times in nanoseconds since 1970. */
    static int setTimes(Path p, int flags, long atime, long mtime) {
        if (p == null) return ENOENT;
        try {
            Files.getFileAttributeView(p, BasicFileAttributeView.class).setTimes(
                (flags & 2) != 0 ? FileTime.from(mtime, TimeUnit.NANOSECONDS) : null,
                (flags & 1) != 0 ? FileTime.from(atime, TimeUnit.NANOSECONDS) : null,
                null);
            return 0;
        } catch (IOException | RuntimeException x) {
            return error(x);
        }
    }

    /** The error code for what java.nio threw. */
    static int error(Throwable x) {
        if (x instanceof NoSuchFileException) return ENOENT;
        if (x instanceof AccessDeniedException) return EACCES;
        if (x instanceof FileAlreadyExistsException) return EEXIST;
        if (x instanceof DirectoryNotEmptyException) return ENOTEMPTY;
        if (x instanceof NotDirectoryException) return ENOTDIR;
        if (x instanceof AtomicMoveNotSupportedException) return EXDEV;
        if (x instanceof FileSystemLoopException) return ELOOP;
        if (x instanceof UnsupportedOperationException) return ENOTSUP;
        if (x instanceof FileSystemException) {
            // the JDK gives the other errors of the system call as its message (strerror)
            String r = ((FileSystemException) x).getReason();
            if (r == null) return EIO;
            switch (r) {
                case "Not a directory": return ENOTDIR;
                case "Is a directory": return EISDIR;
                case "Directory not empty": return ENOTEMPTY;
                case "Invalid cross-device link": return EXDEV;
                case "Too many levels of symbolic links": return ELOOP;
                case "Operation not permitted": return EPERM;
                case "Read-only file system": return EROFS;
                case "Invalid argument": return EINVAL;
                case "File name too long": return ENAMETOOLONG;
                case "Device or resource busy": return EBUSY;
                case "Permission denied": return EACCES;
                case "No such file or directory": return ENOENT;
                case "File exists": return EEXIST;
                default: return EIO;
            }
        }
        return EIO;
    }
}
