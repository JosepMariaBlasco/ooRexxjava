/* Semaphore timeouts whose deadline falls on a whole second.                */
/* SysSemaphore::createTimeOut() (Unix's) leaves tv_nsec = 1000000000, which */
/* is refused (EINVAL): wait() says "posted" and acquire() gives up, at once */
/* (oorexx-bridges, oorexx-bugs/2026-12-15-semaphore-timeout-carry.md).      */
/* How often depends on the real-time clock's resolution. Expected: all 0.   */
parse source os .
say os || "," .rexxinfo~revision
whole = 0; steps = 0; least = 1000000; p = time("L")~right(6)
do 20000
  u = time("L")~right(6)
  if u~right(3) = "000" then whole += 1
  if u > p then do; steps += 1; least = min(least, u - p); end
  p = u
end
say "clock: whole ms" whole "of 20000; steps" steps || ", the least" least "us"

e = .EventSemaphore~new; hit = 0
do 60                                  -- half a second, from .500
  u = time("L")~right(6); w = (500000 - u) // 1000000
  if w < 0 then w += 1000000
  call SysSleep max(0, w/1000000 - 0.0005)
  if e~wait(0.5) then hit += 1
end
say "wait(0.5) from .500: 'posted'" hit "of 60"

hit = 0
do 3000; if e~wait(0.02) then hit += 1; end
say "wait(0.02): 'posted'" hit "of 3000"

m = .MutexSemaphore~new; ready = .EventSemaphore~new; done = .EventSemaphore~new
.Holder~new~start("hold", m, ready, done)
ready~wait; early = 0; got = 0
do 3000
  t = .DateTime~new
  if m~acquire(0.004) then got += 1
  if (.DateTime~new - t)~totalMicroseconds < 2000 then early += 1
end
done~post
say "acquire(0.004) of a held mutex: ended in under 2 ms" early "of 3000, acquired" got

::class Holder
::method hold unguarded
  use arg m, ready, done
  m~acquire; ready~post; done~wait; m~release
