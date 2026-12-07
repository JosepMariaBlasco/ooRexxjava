# JAVA's own platform files

ooRexx chooses its platform code by directory (`platform/unix`,
`platform/windows`). This build uses a third, `platform/java`
(`ORX_PLATFORM_DIR`, set in our patch for the WASI build), which
`scripts/platform-java.sh` makes in the source tree: a mirror of
`platform/unix` whose files include unix's, and then the files of this
directory in their place, with the same paths from the tree's root
(`interpreter/platform/java/SysFileSystem.cpp`, say).

Today this directory has no file: `platform/java` is exactly the unix
platform (step 1 of `docs/platform-java-inventory.md`). A file put here is
one JAVA has taken.
