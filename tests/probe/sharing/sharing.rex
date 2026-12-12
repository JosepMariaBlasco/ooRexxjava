/* sharing.rex -- what a second open of a file that a stream already has open gives,
   for each pair of OPEN options (native Windows passes sharing modes to _sopen()),
   and then what java.nio does with Windows' sharing modes (SharingProbe.java).
   A measurement, not a test: run it natively and with rexxj and compare. */
parse source . . me
here = filespec('L', me)
scratch = .File~temporaryPath || .File~separator || 'rexxj-sharing-'random(1, 99999)
call SysMkDir scratch
f = scratch || .File~separator || 'shared.txt'

firsts  = .array~of('IMPLICIT LINEOUT', 'BOTH SHARED', 'BOTH', 'READ', 'READ SHARED', -
                    'WRITE APPEND', 'BOTH SHAREREAD', 'BOTH SHAREWRITE')
seconds = .array~of('WRITE REPLACE', 'WRITE APPEND', 'READ', 'READ SHARED', 'BOTH SHARED', -
                    'WRITE APPEND SHARED', 'IMPLICIT LINEIN', 'IMPLICIT LINEOUT')
do first over firsts
  do second over seconds
    call SysFileDelete f
    call lineout f, 'line one'; call lineout f
    a = .stream~new(f)
    ra = open(a, first)
    b = .stream~new(f)
    rb = open(b, second)
    say left(first, 16) '|' left(second, 20) '|' left(ra, 8) '|' rb '|' b~description
    a~close; b~close
  end
end
call SysFileDelete f
call SysRmDir scratch

say
'java "'here'SharingProbe.java"'
say '(java rc' rc')'
exit

open: procedure
  use arg s, how
  select
    when how == 'IMPLICIT LINEOUT' then do; s~lineout('x'); return s~state; end
    when how == 'IMPLICIT LINEIN' then do; s~linein; return s~state; end
    otherwise return s~open(how)
  end
