import rexxjvm.Rexx;

/**
 * Runs one Rexx program in the embedded mode (rexxjvm.Rexx), as rexx.cmd would run it:
 * java -cp rexxj.jar;out EmbedRun program [args...]. What it says goes to standard
 * output; its result, or the condition it raised, to standard error. Used by
 * tests/windows/embed.ps1.
 */
public final class EmbedRun {
    public static void main(String[] args) {
        String[] rest = java.util.Arrays.copyOfRange(args, 1, args.length);
        try (Rexx rexx = Rexx.start(); Rexx.Interpreter in = rexx.newInterpreter()) {
            String r = in.callProgram(args[0], rest);
            System.out.flush();
            System.err.println("(result " + r + ")");
        } catch (Rexx.RexxException x) {
            System.out.flush();
            System.err.println("(" + x.getMessage() + ")");
            System.exit(1);
        }
    }
}
