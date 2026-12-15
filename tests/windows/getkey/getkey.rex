/* getkey.rex -- SysGetKey, SysCls and SysGetErrorText's console, on a real
 * console of Windows (a pseudo-console, ConPTY, which getkey.py makes with the
 * Python package pywinpty, installed here).  For a CI runner: it installs a
 * package.  Runs keys.rex in it, with the Rexx that runs this program, and
 * shows what it wrote.
 */
parse source . . me; call directory filespec("L", me)      -- oorexxjava: wherever it is run from
address system "python -m pip install -q pywinpty"
address system 'python getkey.py "'.RexxInfo~executable'"'
