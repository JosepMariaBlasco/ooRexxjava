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

    // The rules of file names (rexxjvm.Names).  A function that answers with
    // a name returns 0 for "no", else the bytes the name needs with its NUL,
    // and writes it only if it fits in size.  A null name is a null pointer.
    // cwd, home, user: what the name is resolved against (the module's
    // current directory, HOME and USER; the last two may be null).
    __attribute__((import_module("rexxjvm"), import_name("names_qualify")))
    int rxj_names_qualify(const char *name, int mode, const char *cwd, const char *home, const char *user,
                          char *buf, int size);
    __attribute__((import_module("rexxjvm"), import_name("names_search")))
    int rxj_names_search(const char *name, const char *path, const char *extension, int mode,
                         const char *cwd, const char *home, const char *user, char *buf, int size);
    __attribute__((import_module("rexxjvm"), import_name("names_case_sensitive")))
    int rxj_names_case_sensitive(const char *name);
    __attribute__((import_module("rexxjvm"), import_name("names_hidden")))
    int rxj_names_hidden(const char *name);
    __attribute__((import_module("rexxjvm"), import_name("names_root")))
    int rxj_names_root(int which, char *buf, int size);
    __attribute__((import_module("rexxjvm"), import_name("names_temporary")))
    int rxj_names_temporary(const char *tmpdir, char *buf, int size);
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

    // rxj_names_qualify()'s modes
    enum { Qualify = 0, Tilde = 1, Normalize = 2 };
    // rxj_names_search()'s modes: a program's name (as given and in lower
    // case, with the extension), a name along a path, a name by itself
    enum { SearchName = 0, SearchPath = 1, CheckFile = 2 };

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
