/* names.rex: what this ooRexx does with the names of files.

   A measurement, not a check: it prints what the interpreter answers, to be
   compared between two interpreters on the same machine (rexxj and native
   ooRexx, on Linux and on Windows: docs/platform-java-paths-design.md, "How
   it is tested").  The lines that begin "who:" say who runs and are expected
   to differ; every other line should be the same.

   It works in a directory of its own under the temporary directory, which it
   removes at the end; that directory, its name and its parent, the home
   directory and this program's own directory are printed as <scratch>,
   <scratch-name>, <tmp>, <home> and <here>.

     rexx names.rex            (or rexxj names.rex)
*/
parse source system . me
parse version version
say 'who: source   ['system']'
say 'who: version  ['version']'
say 'who: platform ['.RexxInfo~platform']'
say 'who: exe      ['.RexxInfo~executable']'
say 'who: tmp      ['.File~temporaryPath']'
say 'who: cwd      ['directory()']'

start = directory()
.local~here = filespec('L', me)
.local~home = value('HOME', , 'ENVIRONMENT')
if .home == '' then .local~home = value('USERPROFILE', , 'ENVIRONMENT')
sep = .File~separator
base = .File~temporaryPath
if right(base, 1) \== sep then base = base || sep
scratch = SysTempFileName(base'orx-names-?????')
if SysMkDir(scratch) \= 0 then do
  say 'cannot make' scratch
  exit 1
end
call directory scratch
.local~scratch = directory()
/* everything below is made, and removed, in the current directory */
if \SysIsFileDirectory(scratch) | filespec('N', .scratch) \== filespec('N', scratch) then do
  say 'cannot change to' scratch': in' .scratch
  exit 1
end
say 'who: scratch  ['.scratch']'

say
say '== facts'
call fact '.File~separator'
call fact '.File~pathSeparator'
call fact '.RexxInfo~directorySeparator'
call fact '.RexxInfo~pathSeparator'
call fact '.endOfLine~c2x'
call fact '.RexxInfo~endOfLine~c2x'
call fact '.File~isCaseSensitive'
call fact '.RexxInfo~caseSensitiveFiles'
call fact '.File~new(".")~isCaseSensitive'
call fact '.File~listRoots'
call fact 'address()'
call fact 'directory()'
call fact 'qualify("~") == .home'

say
say '== names: qualify, FILESPEC, .File (nothing is created)'
names = .array~of('', '.', '..', 'a', 'a.txt', './a', 'dir/a', 'dir/../a', 'dir/./a', 'dir//a', -
  'dir/', 'dir/sub/', '../up', '../../up2', '/', '/abs/x', '//abs//x', '/abs/../x', -
  '~', '~/x', '~nobodyhere/x', 'a b.txt', '.hidden', 'a.b.c', 'noext.', 'a ', ' a', -
  'UPPER.TXT', 'a*b', 'a?b', 'a:b', -
  'dir\a', 'dir\..\a', 'dir\', '\', '\abs\x', '\abs\..\x', 'dir/sub\a', -
  'C:', 'C:x', 'C:\x', 'C:/x', 'c:\Dir\..\x', 'C:\', 'Q:x', 'Q:\x', -
  '\\server\share', '\\server\share\x', '//server/share/x', '\\?\C:\x', '\\.\NUL', -
  'NUL', 'CON', 'nul.txt', 'COM1')
do n over names
  q = '"'n'"'
  say 'name ['n']'
  say '  qualify   'try('qualify('q')')
  say '  stream    'try('.stream~new('q')~qualify')
  say '  filespec  D'try('filespec("D",'q')') 'P'try('filespec("P",'q')') -
      'L'try('filespec("L",'q')') 'N'try('filespec("N",'q')') 'E'try('filespec("E",'q')')
  if n == '' then iterate
  say '  File      path'try('.File~new('q')~path') 'name'try('.File~new('q')~name') -
      'parent'try('.File~new('q')~parent') 'ext'try('.File~new('q')~extension')
  say '  File      abs'try('.File~new('q')~absolutePath') 'string'try('.File~new('q')~string')
end
say 'File with a parent'
do p over .array~of('dir', 'dir/', 'dir\', '/abs', '.', '')
  do n over .array~of('a', 'sub/a', '../a', '/a', '\a')
    say '  ['n'] in ['p']: path'try('.File~new("'n'","'p'")~path') -
        'abs'try('.File~new("'n'","'p'")~absolutePath')
  end
end

say
say '== files'
call SysMkDir 'dir'
call SysMkDir 'dir/sub'
do f over .array~of('a.txt', 'B.TXT', 'x.y.z', 'dir/a b.txt', 'dir/.hidden', 'dir/sub/c.rex')
  call lineout f, 'line of' f
  call lineout f
end
call lineout 'dir/ext.rex', 'parse source . . s; return s'
call lineout 'dir/ext.rex'
do n over .array~of('a.txt', 'A.TXT', 'b.txt', 'x.y.z', 'dir', 'DIR', 'dir/', 'dir\', 'dir/sub/c.rex', -
    'dir\sub\c.rex', './dir/../a.txt', 'dir/a b.txt', 'dir/.hidden', 'nothere', 'dir/nothere/x')
  q = '"'n'"'
  say 'file ['n']'
  say '  Sys       exists'try('SysFileExists('q')') 'isFile'try('SysIsFile('q')') -
      'isDir'try('SysIsFileDirectory('q')')
  say '  stream    'try('stream('q',"C","QUERY EXISTS")') 'size'try('stream('q',"C","QUERY SIZE")')
  say '  File      exists'try('.File~new('q')~exists') 'isFile'try('.File~new('q')~isFile') -
      'isDir'try('.File~new('q')~isDirectory') 'length'try('.File~new('q')~length') -
      'hidden'try('.File~new('q')~isHidden')
end

say
say '== SysFileTree'
do p over .array~of('*', '*.txt', '*.TXT', '*.*', 'a.*', 'dir', 'dir/', 'dir/*', 'dir\*', 'dir/sub/*.rex', -
    '.', './*', 'nothere*', 'c.rex', 'dir/../*.txt')
  do o over .array~of('FO', 'DO', 'BO', 'FSO')
    say '['p'] 'o': 'tree(p, o)
  end
end
say '.File~list'
do p over .array~of('.', 'dir', 'dir/', 'dir/sub', 'nothere', 'a.txt')
  say '  ['p'] list'try('.File~new("'p'")~list~sort') 'listFiles'try('.File~new("'p'")~listFiles~sort')
end

say
say '== search'
path = .scratch || .File~pathSeparator || .scratch || sep'dir' || .File~pathSeparator || 'dir'sep'sub'
call value 'ORXNAMES', path, 'ENVIRONMENT'
do n over .array~of('a.txt', 'A.TXT', 'a b.txt', 'c.rex', 'sub/c.rex', 'sub\c.rex', 'nothere')
  say '['n'] SysSearchPath'try('SysSearchPath("ORXNAMES","'n'")') -
      'searchPath'try('.File~searchPath("'n'", value("ORXNAMES", , "ENVIRONMENT"))')
end
say 'call'
do n over .array~of('dir/ext.rex', 'dir\ext.rex', './dir/ext.rex', 'dir/sub/../ext.rex', 'DIR/EXT.REX')
  say '  ['n'] 'try('"'n'"()')
end

say
say '== directory()'
/* each line starts again from the scratch directory */
do steps over .array~of('dir', 'dir sub', 'dir ..', 'dir/sub', 'dir/sub ../..', 'dir\sub', 'dir\sub ..\..', -
    '.', './dir', 'nothere', 'DIR', 'DIR/SUB', 'dir/', 'dir\', 'dir/sub/', 'dir/../dir', '..', '/', '\', -
    '~', .scratch, .scratch'/dir', .scratch'\dir')
  call directory .scratch
  line = ''
  do d over steps~makeArray(' ')
    line = line '['show(d)~strip('B', '[]')']' try('directory("'d'")')
  end
  say strip(line) 'then'try('directory()') 'qualify(x)'try('qualify("x")')
end
call directory .scratch
say '[] 'try('directory("")')

say
say '== making, copying, moving, deleting'
call fact 'filespec("L", SysTempFileName("t????.tmp"))'
call fact 'filespec("N", SysTempFileName("t????.tmp"))~translate("#", "0123456789", "#")'
call fact 'filespec("N", SysTempFileName("dir/t????.tmp"))~translate("#", "0123456789", "#")'
call fact 'filespec("L", SysTempFileName("dir/t????.tmp"))'
call fact 'filespec("L", SysTempFileName("dir\t????.tmp"))'
call fact 'SysMkDir("dir")'
call fact 'SysMkDir("new/deep")'
call fact 'SysMkDir("new")'
call fact 'SysMkDir("new\back")'
call fact '.File~new("made/deep/er")~makeDirs'
call fact 'SysFileCopy("a.txt", "dir/copy.txt")'
call fact 'SysFileCopy("a.txt", "dir")'
call fact 'SysFileCopy("nothere", "x")'
call fact 'SysFileMove("dir/copy.txt", "moved.txt")'
call fact 'SysFileMove("moved.txt", "dir\moved.txt")'
call fact '.File~new("B.TXT")~renameTo(.File~new("b2.txt"))'
call fact 'SysFileDelete("nothere")'
call fact 'SysFileDelete("dir")'
call fact 'SysFileDelete("b2.txt")'
call fact 'SysRmDir("dir")'
call fact 'SysRmDir("nothere")'
call fact 'SysRmDir("made/deep/er")'
call fact '.File~new("made/deep")~delete'
call fact '.File~new("a.txt")~delete'

say
say '== writing with a name'
do n over .array~of('w1.txt', 'dir/w2.txt', 'dir\w3.txt', './dir/../w4.txt', 'nodir/w5.txt')
  say '['n'] lineout'try('lineout("'n'", "one")') 'close['try('stream("'n'","C","CLOSE")')']' -
      'chars'try('chars("'n'")') 'hex'try('c2x(charin("'n'", 1, 10))') 'close['try('stream("'n'","C","CLOSE")')']'
end

say
say '== what is left'
drop t.
call SysFileTree '*', 't.', 'BSO'
say listOf(t.)

/* remove the scratch directory: files, then directories, the deepest first */
all = .array~new
do i = 1 to t.0
  all~append(t.i)
end
all = all~sortWith(.DescendingComparator~new)
call directory start
do f over all
  if SysIsFileDirectory(f) then call SysRmDir f
  else call SysFileDelete f
end
say 'who: scratch removed' SysRmDir(.scratch)
exit 0

fact:
  parse arg expression
  say expression '=' try(expression)
  return

::routine tree
  use strict arg pattern, options
  signal on syntax
  ret = SysFileTree(pattern, 't.', options)
  return '['ret']' listOf(t.)
syntax:
  return '!'condition('O')~code

::routine listOf
  use arg t.
  if \datatype(t.0, 'W') then return '(no count)'
  a = .array~new
  do i = 1 to t.0
    a~append(t.i)
  end
  return show(a~sort)

/* the value of an expression as text in brackets, or !code if it raises an error */
::routine try
  use strict arg expression
  signal on syntax
  interpret 'v =' expression
  return show(v)
syntax:
  return '!'condition('O')~code

/* a value as text: the three directories that change from run to run by name */
::routine show
  use strict arg v
  if v~isNil then return '(nil)'
  if v~isA(.array) then do
    s = ''
    do i over v
      s = s show(i)
    end
    return '('v~items':'s')'
  end
  s = v~string
  if .scratch~isA(.string), .scratch \== '' then do
    s = s~changeStr(.scratch, '<scratch>')
    s = s~changeStr(filespec('N', .scratch), '<scratch-name>')
    tmp = filespec('L', .scratch)
    if tmp~length > 1 then tmp = tmp~left(tmp~length - 1)
    s = s~changeStr(tmp, '<tmp>')
  end
  if .here \== '' then s = s~changeStr(.here, '<here>')
  if .home \== '' then s = s~changeStr(.home, '<home>')
  return '['s']'
