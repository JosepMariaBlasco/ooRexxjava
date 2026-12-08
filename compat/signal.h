/* WASI compatibility: wasi-libc has signal() (emulated: only what the program raises
   itself) but no sigaction(). Enough of it for ooRexx's Unix code to compile as it is:
   the handler is set with signal(), and no handler is reported as set before. The
   host's signals do not come this way at all (orx_wasi_host.c, orxWasmStartSignals). */
#ifndef ORX_WASI_SIGNAL_H
#define ORX_WASI_SIGNAL_H
#include_next <signal.h>
#ifdef __cplusplus
extern "C" {
#endif
#ifndef SA_RESTART
#define SA_RESTART 0x10000000
#endif
struct sigaction { void (*sa_handler)(int); sigset_t sa_mask; int sa_flags; };
static inline int orx_wasi_sigfillset(sigset_t *set) { (void)set; return 0; }
#define sigfillset(s) orx_wasi_sigfillset(s)
static inline int sigaction(int sig, const struct sigaction *act, struct sigaction *old)
{
    if (old != 0) { old->sa_handler = 0; old->sa_flags = 0; }
    if (act != 0) { return signal(sig, act->sa_handler) == SIG_ERR ? -1 : 0; }
    return 0;
}
#ifdef __cplusplus
}
#endif
#endif
