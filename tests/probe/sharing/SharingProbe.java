// SharingProbe.java -- whether java.nio can open a file with Windows' sharing modes
// (com.sun.nio.file.ExtendedOpenOption.NOSHARE_READ, NOSHARE_WRITE, NOSHARE_DELETE),
// as native ooRexx's streams do through _sopen(): a second open of a file that is
// already open, for each pair. Run with "java SharingProbe.java" in any directory.
import com.sun.nio.file.ExtendedOpenOption;
import java.nio.channels.FileChannel;
import java.nio.file.*;
import java.util.*;

public class SharingProbe {
    record Way(String name, Set<OpenOption> options) {}

    static Way way(String name, OpenOption... o) {
        return new Way(name, new HashSet<>(Arrays.asList(o)));
    }

    public static void main(String[] args) throws Exception {
        Path dir = Files.createTempDirectory("rexxj-sharingprobe");
        Path f = dir.resolve("shared.txt");
        OpenOption R = StandardOpenOption.READ, W = StandardOpenOption.WRITE,
            T = StandardOpenOption.TRUNCATE_EXISTING, NR = ExtendedOpenOption.NOSHARE_READ,
            NW = ExtendedOpenOption.NOSHARE_WRITE;
        List<Way> firsts = List.of(
            way("RW share all", R, W), way("RW deny RW", R, W, NR, NW),
            way("RW deny W", R, W, NW), way("R deny W", R, NW), way("R share all", R));
        List<Way> seconds = List.of(
            way("W trunc deny RW", W, T, NR, NW), way("W deny W", W, NW), way("R deny W", R, NW),
            way("R share all", R), way("RW share all", R, W));
        for (Way a : firsts) {
            for (Way b : seconds) {
                Files.writeString(f, "line one\n");
                String ra, rb;
                try (FileChannel ca = FileChannel.open(f, a.options())) {
                    ra = "ok";
                    try (FileChannel cb = FileChannel.open(f, b.options())) {
                        rb = "ok";
                    } catch (Exception x) {
                        rb = x.getClass().getSimpleName() + ": " + x.getMessage();
                    }
                } catch (Exception x) {
                    ra = x.getClass().getSimpleName();
                    rb = "-";
                }
                System.out.printf("java %-13s | %-16s | %-3s | %s%n", a.name(), b.name(), ra, rb);
            }
        }
        Files.deleteIfExists(f);
        Files.deleteIfExists(dir);
    }
}
