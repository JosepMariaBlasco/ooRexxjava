import java.io.File;
import java.nio.file.*;
import java.util.*;

/** Which of Java's ways lists Windows' named pipes, for the JVMs that cannot call WaitNamedPipe() (11 to 21). */
public class PipeList {
    interface Way { Collection<String> names() throws Exception; }
    static void say(String what, Way w) {
        long t = System.nanoTime();
        String r;
        try {
            Collection<String> n = w.names();
            r = n == null ? "null" : n.size() + " names, ours " + n.stream().anyMatch(s -> s.endsWith("orx-probe"));
        } catch (Throwable x) {
            r = x.toString();
        }
        System.out.println(what + ": " + r + " (" + (System.nanoTime() - t) / 1000 + " us)");
    }
    static List<String> stream(Path p) throws Exception {
        List<String> l = new ArrayList<>();
        try (DirectoryStream<Path> d = Files.newDirectoryStream(p)) { for (Path x : d) l.add(x.toString()); }
        return l;
    }
    static List<String> list(String s) { String[] a = new File(s).list(); return a == null ? null : Arrays.asList(a); }
    public static void main(String[] a) throws Exception {
        System.out.println("Java " + System.getProperty("java.version"));
        Process server = new ProcessBuilder("powershell", "-NoProfile", "-Command",
            "$p = New-Object System.IO.Pipes.NamedPipeServerStream('orx-probe', [System.IO.Pipes.PipeDirection]::InOut, 1); 'ready'; $p.WaitForConnection(); 'connected'; Start-Sleep 60")
            .redirectErrorStream(true).start();
        java.io.BufferedReader r = new java.io.BufferedReader(new java.io.InputStreamReader(server.getInputStream()));
        System.out.println(r.readLine());
        for (String s : new String[] { "\\\\.\\pipe\\", "\\\\.\\pipe", "\\\\.\\pipe\\\\", "\\\\?\\pipe\\", "\\\\.\\pipe\\.", "\\\\localhost\\pipe\\" }) {
            System.out.println("File(" + s + ") is " + new File(s));
            say("File.list " + s, () -> list(s));
            say("DirectoryStream " + s, () -> stream(Paths.get(s)));
        }
        Thread.sleep(500);
        System.out.println("connected by listing: " + r.ready());
        server.destroyForcibly();
    }
}
