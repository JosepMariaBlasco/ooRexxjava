/*
 * ooRexx on the JVM: what the JAVA platform asks its host (the Java launcher,
 * oorexxjava's host/, class rexxjvm.Platform) instead of deciding it at
 * compile time.  One module runs on every system a JVM runs on, and the
 * image is made on another machine, so nothing here may be a constant of the
 * build or be kept in the image.
 */
#ifndef Included_SysJavaHost
#define Included_SysJavaHost

#include <string.h>

extern "C"
{
    // a fact of the host as text (UTF-8, NUL-terminated); 1 if it fitted
    __attribute__((import_module("rexxjvm"), import_name("platform_fact")))
    int rxj_platform_fact(int which, char *buf, int size);

}

class SysJavaHost
{
 public:
    // the numbers are rexxjvm.Platform's
    enum Fact
    {
        DirectorySeparator = 1,     // .File~separator: "/", or "\" on Windows
        PathSeparator = 2,          // .File~pathSeparator: ":" or ";"
        LineEnd = 3,                // .endOfLine: LF or CRLF
        FactCount
    };

    /**
     * A fact of the host.  Asked once and kept for the life of the process
     * (never in the image).
     *
     * @param which  The fact.
     *
     * @return The text; an empty string if the host does not answer.
     */
    static inline const char *fact(Fact which)
    {
        static char facts[FactCount][16];
        static bool asked[FactCount];
        if (!asked[which])
        {
            if (!rxj_platform_fact(which, facts[which], sizeof(facts[which])))
            {
                facts[which][0] = '\0';
            }
            asked[which] = true;
        }
        return facts[which];
    }
};

#endif
