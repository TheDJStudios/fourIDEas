# Build System

fourIDEas currently detects CMake projects by checking for `CMakeLists.txt`.

Default build directories:

```text
build/debug
build/release
```

The macOS workbench can:

- detect whether CMake is available
- configure a CMake project
- build a CMake project
- display compiler diagnostics in the Problems panel

Tool discovery checks:

- process `PATH`
- common macOS paths
- Homebrew paths
- Xcode Command Line Tools paths
- future project/user custom paths

If CMake is missing, the IDE shows setup guidance instead of assuming it exists.
