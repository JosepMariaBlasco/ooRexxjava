// What java.nio does with Windows' device names (NUL, CON...): which Path it parses,
// whether it says the device exists, and whether FileChannel can open, write and read
// it. Not a test: a measurement (tests/probe/devices/devices.rex runs it).
import java.nio.ByteBuffer;
import java.nio.channels.FileChannel;
import java.nio.file.*;
import java.nio.file.attribute.BasicFileAttributes;
import java.util.*;

public class DevProbe {
    static String t(java.util.concurrent.Callable<Object> c) {
        try { return String.valueOf(c.call()); }
        catch (Throwable e) { return "!" + e.getClass().getSimpleName() + ":" + e.getMessage(); }
    }
    static Path parse(String s) {
        try { return Path.of(s); } catch (Throwable e) { System.out.println("[" + s + "] parse !" + e); return null; }
    }
    public static void main(String[] a) throws Exception {
        String cwd = System.getProperty("user.dir");
        List<String> names = List.of("NUL", "nul", cwd + "\\NUL", cwd + "\\sub\\NUL", "\\\\.\\NUL", "\\\\.\\nul",
            "\\\\?\\NUL", "CONOUT$", "\\\\.\\CONOUT$", "COM1", "\\\\.\\COM1", "NUL.txt");
        for (String s : names) {
            Path p = parse(s);
            if (p == null) continue;
            System.out.println("[" + s + "] path[" + p + "] root[" + p.getRoot() + "] abs[" + t(() -> p.toAbsolutePath()) + "]");
            System.out.println("  exists " + t(() -> Files.exists(p)) + " regular " + t(() -> Files.isRegularFile(p))
                + " dir " + t(() -> Files.isDirectory(p)) + " other " + t(() -> Files.readAttributes(p, BasicFileAttributes.class).isOther())
                + " size " + t(() -> Files.readAttributes(p, BasicFileAttributes.class).size())
                + " dos " + t(() -> Files.readAttributes(p, "dos:attributes")));
            if (s.startsWith("COM") || s.contains("COM1") || s.contains("CONOUT")) continue;
            System.out.println("  write " + t(() -> { try (FileChannel c = FileChannel.open(p, StandardOpenOption.WRITE)) { return c.write(ByteBuffer.wrap("x\n".getBytes())) + " pos " + c.position(); } }));
            System.out.println("  write+create+trunc " + t(() -> { try (FileChannel c = FileChannel.open(p, StandardOpenOption.WRITE, StandardOpenOption.CREATE, StandardOpenOption.TRUNCATE_EXISTING)) { return c.write(ByteBuffer.wrap("x\n".getBytes())) + " size " + t(() -> c.size()); } }));
            System.out.println("  read+write+create " + t(() -> { try (FileChannel c = FileChannel.open(p, StandardOpenOption.READ, StandardOpenOption.WRITE, StandardOpenOption.CREATE)) { return c.read(ByteBuffer.allocate(8)); } }));
            System.out.println("  read " + t(() -> { try (FileChannel c = FileChannel.open(p, StandardOpenOption.READ)) { return c.read(ByteBuffer.allocate(8)); } }));
            System.out.println("  append " + t(() -> { try (FileChannel c = FileChannel.open(p, StandardOpenOption.WRITE, StandardOpenOption.APPEND, StandardOpenOption.CREATE)) { return c.write(ByteBuffer.wrap("x".getBytes())); } }));
        }
        Path dev = parse("\\\\.\\");
        if (dev != null) System.out.println("[\\\\.\\] resolve(NUL) " + t(() -> dev.resolve("NUL")));
        Path drive = Path.of(cwd.substring(0, 3));
        System.out.println("[" + drive + "] resolve(sub/NUL) " + drive.resolve("sub").resolve("NUL"));
        try (var s = Files.list(Path.of(cwd))) { System.out.println("files named like a device left: " + s.filter(x -> x.getFileName().toString().toUpperCase().startsWith("NUL")).toList()); }
    }
}
