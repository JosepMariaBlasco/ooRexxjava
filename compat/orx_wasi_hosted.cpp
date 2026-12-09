/* JAVA's answers to platform/hosted (oorexxwasm's patch 0001), where the interpreter's
   platform code asks the host what differs between hosts. On a JVM on Windows: file
   names as Windows has them, cmd.exe as the shell, and an environment whose names do
   not differ by case (the launcher gives them in upper case: Run.java). On any other
   system nothing, which is Unix's way.

   The objects are 0001's own (windowsHostFileNames(), windowsHostShell()); how their
   names reach WASI is in orx_wasi_fs.c. */
#include "SysFileSystemHosted.hpp"
#include "SystemCommandsHosted.hpp"

extern "C" int orx_wasi_windows(void);

HostFileNames *orxWasmFileNames()
{
    return orx_wasi_windows() ? windowsHostFileNames() : NULL;
}

HostShell *orxWasmShell()
{
    return orx_wasi_windows() ? windowsHostShell() : NULL;
}

extern "C" int orxWasmEnvironmentCaseless()
{
    return orx_wasi_windows();
}

// the end of line of a Windows host's text files (SysWasmHost.hpp): what LINEOUT
// writes, .endOfLine and .RexxInfo~endOfLine; elsewhere Unix's
extern "C" const char *orxWasmLineEnd(void)
{
    return orx_wasi_windows() ? "\r\n" : NULL;
}
