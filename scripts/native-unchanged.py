#!/usr/bin/env python3
"""Does a change to ooRexx leave its native builds as they were?

(oorexxwasm's scripts/native-unchanged.py, 933b591, with JAVA's directories,
platform/wasi and platform/java, among the port's own.)

    python3 scripts/native-unchanged.py BASE NEW [options]

BASE and NEW are two ooRexx source trees (main/trunk as it is, and with the
change).  Four checks, cheapest first; the verdict is for the platform the
script runs on (Linux, macOS, Windows with MSVC in its environment):

1. Files.  What differs between the trees, each file classified:
   documentation (no effect), the port's own directories (platform/emscripten,
   platform/node, platform/hosted, platform/browser, platform/wasi,
   platform/java, wasm/, cmake/wasm-*),
   CMake (checked by 3), C/C++ (checked by 2 and 4), Rexx and other files
   that reach a native build (to review: a native run-time change).
2. unifdef (where the unifdef tool exists): each C/C++ file that differs,
   with the WebAssembly symbols undefined (ORX_WASM*, __EMSCRIPTEN__,
   __wasi__), compared again.  Identical: the file is the same for every
   native platform.  Not a proof by itself (macros, includes), a summary.
3. CMake (not with --quick).  Both trees configured natively (Release), and
   per target compared through CMake's file API: sources, compile flags,
   include paths, definitions, link command.
4. Preprocessor (not with --quick).  Every native translation unit of both
   trees preprocessed with its own command (-E -P, or MSVC's /EP) and
   compared.  The same commands and the same preprocessed text mean the
   compiler gets the same input: the native binaries are the same, and so
   are the test suite's results.

Verdict UNCHANGED: the tests need not run on this platform (building is
enough to see that nothing broke).  Verdict REVIEW: the report says what
differs; whatever is not identity code (comments, blank lines) means
running the platform's tests.

Options:
  --work DIR      where to configure (default: a temporary directory, removed)
  --quick         checks 1 and 2 only (no CMake, no compiler)
  --jobs N        parallel preprocessing (default: the number of CPUs)
  --report FILE   also write the report (Markdown) to FILE
  --cmake ARG     an extra argument for both configures (repeatable)
Exit status: 0 UNCHANGED, 1 REVIEW, 2 error.
"""
import argparse
import concurrent.futures as cf
import difflib
import filecmp
import hashlib
import json
import os
import platform
import re
import shlex
import shutil
import subprocess
import sys
import tempfile

SKIP_DIRS = {".svn", ".git", "node_modules", "__pycache__"}
PORT_DIRS = re.compile(r"(^|/)platform/(emscripten|node|hosted|browser|wasi|java)(/|$)|^wasm/|^cmake/wasm-")
DOC = re.compile(r"(\.md|readme[^/]*|\.1)$|^(CHANGES|ReleaseNotes|CONTRIBUTORS|NOTICE|CMake-build-readme\.txt|files\.html|release-steps\.md)$", re.I)
CCODE = re.compile(r"\.(c|cc|cpp|cxx|h|hh|hpp|hxx|inc)$", re.I)
CMAKE = re.compile(r"(^|/)CMakeLists\.txt$|\.cmake$|\.cmake\.in$|\.in\.cmake$")
REXX = re.compile(r"\.(orx|cls|rex|rexx|testGroup|frm)$", re.I)
WASM_SYMBOLS = ["ORX_WASM", "ORX_WASM_RXSOCK", "ORX_WASM_RXUNIXSYS", "ORX_WASI", "__EMSCRIPTEN__", "__wasi__"]


def files(tree):
    out = {}
    for root, dirs, names in os.walk(tree):
        dirs[:] = sorted(d for d in dirs if d not in SKIP_DIRS)
        for n in names:
            full = os.path.join(root, n)
            out[os.path.relpath(full, tree).replace(os.sep, "/")] = full
    return out


def classify(rel):
    if PORT_DIRS.search(rel):
        return "port"
    if DOC.search(rel):
        return "doc"
    if CMAKE.search(rel):
        return "cmake"
    if CCODE.search(rel):
        return "c"
    if REXX.search(rel):
        return "rexx"
    return "other"


def strip_comments(text):
    """C/C++ text without comments and blank lines (a rough tokenizer: strings
    and character literals are kept as they are)."""
    out, i, n = [], 0, len(text)
    while i < n:
        c = text[i]
        if c in "\"'":
            j = i + 1
            while j < n and text[j] != c:
                j += 2 if text[j] == "\\" else 1
            out.append(text[i:j + 1])
            i = j + 1
        elif text.startswith("//", i):
            j = text.find("\n", i)
            i = n if j < 0 else j
        elif text.startswith("/*", i):
            j = text.find("*/", i + 2)
            i = n if j < 0 else j + 2
            out.append(" ")
        else:
            out.append(c)
            i += 1
    lines = [re.sub(r"\s+", " ", l).strip() for l in "".join(out).splitlines()]
    return "\n".join(l for l in lines if l)


def unifdef(path, symbols):
    r = subprocess.run(["unifdef"] + [f"-U{s}" for s in symbols] + [path],
                       capture_output=True, text=True, errors="replace")
    if r.returncode not in (0, 1):
        raise RuntimeError(f"unifdef {path}: {r.stderr.strip()}")
    return r.stdout


def wasm_symbols(texts):
    found = set(WASM_SYMBOLS)
    for t in texts:
        found.update(re.findall(r"\b(ORX_WASM\w*|ORX_WASI\w*)\b", t))
    return sorted(found)


# ------------------------------------------------------------------ CMake
def configure(src, build, extra):
    os.makedirs(os.path.join(build, ".cmake", "api", "v1", "query"), exist_ok=True)
    open(os.path.join(build, ".cmake", "api", "v1", "query", "codemodel-v2"), "w").close()
    # a generator that writes compile_commands.json (not Visual Studio's)
    if shutil.which("ninja"):
        gen = ["-G", "Ninja"]
    elif os.name == "nt":
        gen = ["-G", "NMake Makefiles"]
    else:
        gen = ["-G", "Unix Makefiles"]
    # the same build level for both trees (an svn working copy and an export
    # would otherwise differ in ORX_BLD): the last -D wins, so --cmake may
    # still give another
    cmd = ["cmake", "-S", src, "-B", build, "-DCMAKE_BUILD_TYPE=Release",
           "-DCMAKE_EXPORT_COMPILE_COMMANDS=ON", "-DBUILD_DOCS=OFF",
           "-DORX_BLD_LVL=0"] + gen + extra
    r = subprocess.run(cmd, capture_output=True, text=True, errors="replace")
    if r.returncode != 0:
        raise RuntimeError(f"cmake {src} failed:\n{r.stdout[-3000:]}\n{r.stderr[-3000:]}")


class Norm:
    """Replaces the source and build directories by SRC and BLD."""

    def __init__(self, src, build):
        self.pairs = []
        for real, tag in ((build, "BLD"), (src, "SRC")):
            for form in {real, os.path.realpath(real)}:
                back = form.replace("/", "\\")
                # as written, with forward slashes, with backslashes, and with
                # backslashes doubled (__FILE__ in a C string on Windows)
                for v in {form, form.replace("\\", "/"), back, back.replace("\\", "\\\\")}:
                    self.pairs.append((v, tag))
        self.pairs.sort(key=lambda p: -len(p[0]))

    def __call__(self, s):
        for a, b in self.pairs:
            s = s.replace(a, b)
        if os.name == "nt":
            s = s.replace("\\", "/")
        return s


def codemodel(build, norm):
    reply = os.path.join(build, ".cmake", "api", "v1", "reply")
    index = sorted(f for f in os.listdir(reply) if f.startswith("index-"))[-1]
    idx = json.load(open(os.path.join(reply, index)))
    cm_file = idx["reply"]["codemodel-v2"]["jsonFile"]
    cm = json.load(open(os.path.join(reply, cm_file)))
    targets = {}
    for t in cm["configurations"][0]["targets"]:
        tj = json.load(open(os.path.join(reply, t["jsonFile"])))
        groups = []
        for g in tj.get("compileGroups", []):
            groups.append({
                "language": g.get("language"),
                "flags": [norm(f["fragment"]) for f in g.get("compileCommandFragments", [])],
                "includes": [norm(i["path"]) for i in g.get("includes", [])],
                "defines": sorted(d["define"] for d in g.get("defines", [])),
            })
        sources = sorted((norm(s["path"]), s.get("compileGroupIndex", -1)) for s in tj.get("sources", []))
        link = tj.get("link") or tj.get("archive") or {}
        targets[tj["name"]] = {
            "type": tj.get("type"),
            "sources": [[p, json.dumps(groups[i], sort_keys=True) if i >= 0 else None] for p, i in sources],
            "link": [norm(f["fragment"]) for f in link.get("commandFragments", [])],
            "artifacts": sorted(norm(a["path"]) for a in tj.get("artifacts", [])),
        }
    return targets


def compare_targets(a, b):
    diffs = []
    for name in sorted(set(a) | set(b)):
        if name not in a:
            diffs.append(f"target `{name}` only with the change")
        elif name not in b:
            diffs.append(f"target `{name}` only without the change")
        elif a[name] != b[name]:
            for key in ("type", "sources", "link", "artifacts"):
                if a[name][key] != b[name][key]:
                    x = a[name][key] if isinstance(a[name][key], list) else [a[name][key]]
                    y = b[name][key] if isinstance(b[name][key], list) else [b[name][key]]
                    sx = {json.dumps(v) for v in x}
                    sy = {json.dumps(v) for v in y}
                    gone, new = sorted(sx - sy), sorted(sy - sx)
                    detail = "; ".join(["-" + v[:160] for v in gone[:2]] + ["+" + v[:160] for v in new[:2]])
                    diffs.append(f"target `{name}`, {key}: {len(gone)} without, {len(new)} with the change: {detail}")
    return diffs


# ------------------------------------------------------------ preprocessor
def tu_commands(build, norm):
    cc = json.load(open(os.path.join(build, "compile_commands.json")))
    out = {}
    for e in cc:
        # on Windows the command stays a string: cmd's quoting is not POSIX's
        args = e.get("arguments") or (e["command"] if os.name == "nt" else shlex.split(e["command"]))
        key = (norm(os.path.normpath(os.path.join(e["directory"], e["file"]))),
               norm(e.get("output", "")))
        out[key] = (args, e["directory"])
    return out


def preprocess_args(args):
    if isinstance(args, str):             # Windows: a command line for cmd
        s = re.sub(r'(?i)\s[/-](c|showIncludes)(?=\s)', " ", " " + args + " ")
        s = re.sub(r'(?i)\s[/-]F[od]("[^"]*"|\S*)', " ", s)
        return s.strip() + " /EP"
    a = list(args)
    msvc = os.path.basename(a[0]).lower().startswith("cl")
    res = []
    skip = False
    for x in a:
        if skip:
            skip = False
            continue
        if msvc:
            if x.lower() in ("/c", "-c") or x.lower().startswith(("/fo", "-fo", "/fd", "-fd", "/showincludes")):
                continue
        else:
            if x == "-o":
                skip = True
                continue
            if x == "-c" or x.startswith("-o") and len(x) > 2 or x in ("-MD", "-MMD") :
                continue
            if x in ("-MF", "-MT", "-MQ"):
                skip = True
                continue
        res.append(x)
    return res + (["/EP"] if msvc else ["-E", "-P"])


def preprocess(job):
    args, cwd, norm_pairs = job
    r = subprocess.run(preprocess_args(args), cwd=cwd, capture_output=True, text=True, errors="replace",
                       shell=isinstance(args, str), env=dict(os.environ, SOURCE_DATE_EPOCH="0"))
    text = r.stdout
    for a, b in norm_pairs:
        text = text.replace(a, b)
    # __DATE__ and __TIME__ (MSVC cannot pin them; gcc and clang do with
    # SOURCE_DATE_EPOCH, set below too)
    text = re.sub(r'"[A-Z][a-z]{2} [ 0-9][0-9] [0-9]{4}"', '"__DATE__"', text)
    text = re.sub(r'"[0-9]{2}:[0-9]{2}:[0-9]{2}"', '"__TIME__"', text)
    lines = [l.rstrip() for l in text.splitlines()]
    text = "\n".join(l for l in lines if l.strip())
    return r.returncode, text


# ------------------------------------------------------------------ main
def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("base")
    ap.add_argument("new")
    ap.add_argument("--work")
    ap.add_argument("--quick", action="store_true")
    ap.add_argument("--jobs", type=int, default=os.cpu_count() or 2)
    ap.add_argument("--report")
    ap.add_argument("--cmake", action="append", default=[])
    o = ap.parse_args()
    base, new = os.path.abspath(o.base), os.path.abspath(o.new)
    plat = {"Linux": "Linux", "Darwin": "macOS", "Windows": "Windows"}.get(platform.system(), platform.system())
    rep = [f"# Native builds unchanged? {plat}", "",
           f"- without the change: `{o.base}`", f"- with the change: `{o.new}`", ""]
    review = []

    # 1. files
    fa, fb = files(base), files(new)
    changed = []
    for rel in sorted(set(fa) | set(fb)):
        if rel not in fa:
            changed.append((rel, "added"))
        elif rel not in fb:
            changed.append((rel, "removed"))
        elif not filecmp.cmp(fa[rel], fb[rel], shallow=False):
            changed.append((rel, "modified"))
    kinds = {}
    for rel, how in changed:
        kinds.setdefault(classify(rel), []).append((rel, how))
    rep.append("## 1. Files")
    rep.append("")
    labels = {"doc": "documentation (no effect)", "port": "the port's own directories",
              "cmake": "CMake (check 3)", "c": "C/C++ outside the port's directories (checks 2 and 4)",
              "rexx": "Rexx outside the port's directories", "other": "other files outside the port's directories"}
    for k in ("doc", "port", "cmake", "c", "rexx", "other"):
        rep.append(f"- {labels[k]}: {len(kinds.get(k, []))}")
    for k in ("rexx", "other"):
        for rel, how in kinds.get(k, []):
            review.append(f"{rel} ({how}): {labels[k]}, reaches native builds")
    rep.append("")

    # 2. unifdef
    rep.append("## 2. unifdef")
    rep.append("")
    cfiles = [(r, h) for r, h in kinds.get("c", []) if h == "modified"]
    for r, h in kinds.get("c", []):
        if h != "modified":
            rep.append(f"- `{r}` {h} (whether native builds compile it: check 3)")
    if not shutil.which("unifdef"):
        rep.append("- not run: no unifdef here (check 4 is the proof)")
    else:
        syms = wasm_symbols(open(fb[r], errors="replace").read() for r, _ in cfiles)
        same = loose = 0
        for r, _ in cfiles:
            x, y = unifdef(fa[r], syms), unifdef(fb[r], syms)
            if x == y:
                same += 1
            elif strip_comments(x) == strip_comments(y):
                loose += 1
                rep.append(f"- `{r}`: the same but for comments and blank lines")
            else:
                d = [l for l in difflib.unified_diff(x.splitlines(), y.splitlines(), lineterm="", n=0)
                     if l[:1] in "+-" and not l.startswith(("+++", "---"))]
                rep.append(f"- `{r}`: differs natively ({len(d)} lines): " + " | ".join(d[:4])[:400])
        rep.append(f"- {len(cfiles)} modified C/C++ files: {same} identical without "
                   f"{', '.join(syms)}, {loose} the same but for comments")
    rep.append("")

    if not o.quick:
        work = o.work or tempfile.mkdtemp(prefix="native-unchanged-")
        try:
            ba, bb = os.path.join(work, "base"), os.path.join(work, "new")
            for d in (ba, bb):
                shutil.rmtree(d, ignore_errors=True)
            configure(base, ba, o.cmake)
            configure(new, bb, o.cmake)
            na, nb = Norm(base, ba), Norm(new, bb)
            # 3. CMake
            rep.append("## 3. CMake (file API, per target)")
            rep.append("")
            ta, tb = codemodel(ba, na), codemodel(bb, nb)
            d = compare_targets(ta, tb)
            rep.append(f"- {len(tb)} targets; {'identical' if not d else str(len(d)) + ' differences'}")
            for x in d:
                rep.append(f"- {x}")
                review.append("CMake: " + x)
            rep.append("")
            # 4. preprocessor
            rep.append("## 4. Preprocessor (every native translation unit)")
            rep.append("")
            ca, cb = tu_commands(ba, na), tu_commands(bb, nb)
            only = sorted(set(ca) ^ set(cb))
            for k in only:
                msg = f"translation unit `{k[0]}` only {'with' if k in cb else 'without'} the change"
                rep.append(f"- {msg}")
                review.append(msg)
            common = sorted(set(ca) & set(cb))
            # resource scripts (Windows): rc has no preprocess-only mode; they
            # are checked as files (check 1), with the headers they include
            rc = [k for k in common if k[0].lower().endswith(".rc")]
            if rc:
                rep.append(f"- {len(rc)} resource scripts (.rc) not preprocessed: checked as files (check 1)")
            common = [k for k in common if k not in rc]
            jobs = []
            for k in common:
                jobs.append((ca[k][0], ca[k][1], na.pairs))
                jobs.append((cb[k][0], cb[k][1], nb.pairs))
            with cf.ThreadPoolExecutor(o.jobs) as ex:
                results = list(ex.map(preprocess, jobs))
            failed = differ = 0
            for i, k in enumerate(common):
                (rca, ta_), (rcb, tb_) = results[2 * i], results[2 * i + 1]
                if rca or rcb:
                    failed += 1
                    review.append(f"`{k[0]}`: the preprocessor failed ({rca}/{rcb})")
                    continue
                if os.name == "nt":
                    ta_, tb_ = ta_.replace("\\", "/"), tb_.replace("\\", "/")
                if ta_ != tb_:
                    differ += 1
                    dl = [l for l in difflib.unified_diff(ta_.splitlines(), tb_.splitlines(), lineterm="", n=0)
                          if l[:1] in "+-" and not l.startswith(("+++", "---"))]
                    msg = f"`{k[0]}`: preprocessed text differs ({len(dl)} lines): " + " | ".join(dl[:4])[:400]
                    rep.append(f"- {msg}")
                    review.append(msg)
            rep.append(f"- {len(common)} translation units in both: {len(common) - differ - failed} identical, "
                       f"{differ} differ, {failed} failed")
            rep.append("")
        finally:
            if not o.work:
                shutil.rmtree(work, ignore_errors=True)

    verdict = "UNCHANGED" if not review else "REVIEW"
    if o.quick and verdict == "UNCHANGED":
        verdict = "UNCHANGED (quick: checks 1 and 2 only)"
    rep.append(f"## Verdict: {verdict}")
    rep.append("")
    if review:
        rep.append("To review (anything but identity code means running the tests here):")
        rep.append("")
        rep += [f"- {x}" for x in review]
    else:
        rep.append("Native builds get the same input: building is enough, the tests need not run.")
    text = "\n".join(rep) + "\n"
    sys.stdout.write(text)
    if o.report:
        with open(o.report, "w", encoding="utf-8") as f:
            f.write(text)
    return 0 if not review else 1


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as e:                 # a check could not run: no verdict
        print(f"native-unchanged: {e}", file=sys.stderr)
        sys.exit(2)
