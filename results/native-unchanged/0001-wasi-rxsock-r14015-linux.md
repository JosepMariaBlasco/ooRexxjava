# Native builds unchanged? Linux

- without the change: `/tmp/nu-base`
- with the change: `/tmp/nu-new`

## 1. Files

- documentation (no effect): 0
- the port's own directories: 0
- CMake (check 3): 0
- C/C++ outside the port's directories (checks 2 and 4): 2
- Rexx outside the port's directories: 0
- other files outside the port's directories: 0

## 2. unifdef

- `extensions/rxsock/rxsock.cpp`: the same but for comments and blank lines
- `extensions/rxsock/rxsockfn.cpp`: the same but for comments and blank lines
- 2 modified C/C++ files: 0 identical without ORX_WASI, ORX_WASM, ORX_WASM_RXSOCK, ORX_WASM_RXUNIXSYS, __EMSCRIPTEN__, __wasi__, 2 the same but for comments

## 3. CMake (file API, per target)

- 42 targets; identical

## 4. Preprocessor (every native translation unit)

- 295 translation units in both: 295 identical, 0 differ, 0 failed

## Verdict: UNCHANGED

Native builds get the same input: building is enough, the tests need not run.
