package rexxjvm;

/**
 * Whether the calling thread's Java stack is running low: the answer to
 * {@code orxWasmNativeStackLow()} (SysWasmHost.hpp, common/platform/java/SysWasmHostJava.cpp).
 *
 * <p>Endive's frames live on the Java stack of the thread that runs the module, so a
 * deep enough nesting (a parenthesised expression, a long recursion) ends in a
 * {@link StackOverflowError} that ends the process; the interpreter asks this every
 * few levels and raises Error 11 instead, which a SYNTAX trap can handle.
 *
 * <p>Java has no way to ask how much stack a thread has left. The probe recurses a
 * method whose frames hold 32 {@code long}s that are still needed after the call
 * (so even a compiled frame keeps them: at least 256 bytes a frame, ~400 when
 * interpreted) deep enough to need {@link #RESERVE} bytes, and catches its own
 * overflow: when it does not fit, the stack is low. What it leaves must hold what
 * the interpreter does between two questions and the trap's handling: 1 MB by
 * default, {@code -Drexxjvm.stackreserve=SIZE}. A question costs a recursion of
 * RESERVE / 256 frames (tens of microseconds once compiled); the interpreter asks
 * only when it goes deeper than it has already found safe.
 */
final class StackProbe {

    /** The Java stack that must be left for the stack not to be low. */
    static final long RESERVE = Run.size("rexxjvm.stackreserve", 1L << 20);

    private static final int FRAMES = (int) Math.max(1, Math.min(Integer.MAX_VALUE, RESERVE / 256));

    /** A sink the probe's result goes to, so that it cannot be computed away. */
    static volatile long sink;

    private StackProbe() {}

    /** Whether the calling thread's Java stack has less than {@link #RESERVE} left. */
    static boolean low() {
        return !has(FRAMES);
    }

    /**
     * Whether the calling thread's Java stack has at least about {@code bytes} left.
     * Counted in interpreted frames (600 to 800 bytes, measured on JDK 21), as a
     * thread's first probe runs; a compiled one asks for less (~256 bytes a frame).
     */
    static boolean has(long bytes) {
        return has((int) Math.max(1, Math.min(Integer.MAX_VALUE, bytes / 768)));
    }

    private static boolean has(int frames) {
        try {
            sink = probe(frames, System.nanoTime());
            return true;
        } catch (StackOverflowError e) {
            return false;
        }
    }

    // 32 longs live across the recursive call: they stay in the frame
    private static long probe(int n, long x) {
        long a0 = x + 1, a1 = x ^ 2, a2 = x + 3, a3 = x ^ 4, a4 = x + 5, a5 = x ^ 6, a6 = x + 7, a7 = x ^ 8;
        long b0 = x + 9, b1 = x ^ 10, b2 = x + 11, b3 = x ^ 12, b4 = x + 13, b5 = x ^ 14, b6 = x + 15, b7 = x ^ 16;
        long c0 = x + 17, c1 = x ^ 18, c2 = x + 19, c3 = x ^ 20, c4 = x + 21, c5 = x ^ 22, c6 = x + 23, c7 = x ^ 24;
        long d0 = x + 25, d1 = x ^ 26, d2 = x + 27, d3 = x ^ 28, d4 = x + 29, d5 = x ^ 30, d6 = x + 31, d7 = x ^ 32;
        long r = n <= 1 ? x : probe(n - 1, x * 31 + n);
        return r + (a0 ^ a1 ^ a2 ^ a3 ^ a4 ^ a5 ^ a6 ^ a7) + (b0 ^ b1 ^ b2 ^ b3 ^ b4 ^ b5 ^ b6 ^ b7)
                 + (c0 ^ c1 ^ c2 ^ c3 ^ c4 ^ c5 ^ c6 ^ c7) + (d0 ^ d1 ^ d2 ^ d3 ^ d4 ^ d5 ^ d6 ^ d7);
    }
}
