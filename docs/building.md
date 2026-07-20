# Building

Required:

- CMake 3.16+
- C++17 compiler
- macOS: Xcode Command Line Tools
- Linux: X11 development headers for the current shell backend
- Windows: Win32 SDK

Build:

```sh
cmake -S . -B build
cmake --build build
```

Run tests:

```sh
ctest --test-dir build
```

Current limitation in this workspace: `cmake` is not installed, so direct clang builds were used for verification.
