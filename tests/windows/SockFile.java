// Makes an AF_UNIX socket file at the path given (bind, then close: on Windows the
// file stays until it is deleted), as rxapi's under JAVA; for sockattr.rex.
import java.net.UnixDomainSocketAddress;
import java.nio.channels.ServerSocketChannel;
import static java.net.StandardProtocolFamily.UNIX;

public class SockFile {
    public static void main(String[] a) throws Exception {
        try (ServerSocketChannel s = ServerSocketChannel.open(UNIX)) {
            s.bind(UnixDomainSocketAddress.of(a[0]));
        }
    }
}
