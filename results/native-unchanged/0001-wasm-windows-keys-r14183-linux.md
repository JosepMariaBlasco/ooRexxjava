# Native builds unchanged? Linux

- without the change: `/home/claude/work/base-tree`
- with the change: `/home/claude/work/new-tree`

## 1. Files

- documentation (no effect): 0
- the port's own directories: 1
- CMake (check 3): 0
- C/C++ outside the port's directories (checks 2 and 4): 1
- Rexx outside the port's directories: 0
- other files outside the port's directories: 0

## 2. unifdef

- not run: no unifdef here (check 4 is the proof)

## 3. CMake (file API, per target)

- 43 targets; identical

## 4. Preprocessor (every native translation unit)

- 296 translation units in both: 296 identical, 0 differ, 0 failed

## Verdict: UNCHANGED

Native builds get the same input: building is enough, the tests need not run.
