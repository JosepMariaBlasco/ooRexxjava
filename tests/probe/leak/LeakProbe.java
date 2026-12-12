import rexxjvm.Rexx;

/**
 * The embedded mode (rexxjvm.Rexx): whether a file that one Rexx left open is still held
 * once that Rexx is closed, seen from another Rexx in the same JVM. Run by leak.rex:
 * java -Drexxjvm.home=DIST -cp DIST\rexxj.jar LeakProbe.java FILE
 */
public class LeakProbe {
    static final String HOLD =
        "s = .stream~new(arg(1)); r = s~open('BOTH'); s~lineout('held');"
        + " if arg(2) == 'keep' then .local~leakprobe = s;"
        + " if arg(2) == 'close' then s~close; return r";
    static final String OPEN =
        "s = .stream~new(arg(1)); r = s~open('READ SHARED'); d = s~description; s~close;"
        + " return r d";

    public static void main(String[] a) {
        String f = a[0];
        for (String how : new String[] { "close", "local", "keep" }) {
            Rexx one = Rexx.start();
            Rexx.Interpreter i = one.newInterpreter();
            String held = i.eval(HOLD, f, how);
            Rexx two = Rexx.start();
            Rexx.Interpreter j = two.newInterpreter();
            String during = j.eval(OPEN, f);
            i.close();
            one.close();
            String after = j.eval(OPEN, f);
            j.close();
            two.close();
            System.out.println("embedded, " + how + ": holder " + held + "; while open: "
                               + during + "; after the holder's Rexx closed: " + after);
        }
    }
}
