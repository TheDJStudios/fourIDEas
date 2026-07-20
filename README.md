# fourIDEas

fourIDEas is a native project-based IDE by TheDJStudios. Its direction is a serious workspace with the density and workflow quality of tools like JetBrains IDEs and Cursor, while staying its own product and keeping shared logic independent from AppKit, Win32, and X11.

## Current Feature List

- Native macOS workbench with top toolbar, activity bar, project explorer, tabbed editor, right AI panel, bottom tool windows, and status bar.
- Welcome screen when no project is open.
- Project explorer with recursive files, expand/collapse, hidden-file toggle, exclusions, context menu actions, refresh, and Git decorations.
- Tabbed source editor with dirty indicators, line numbers, syntax highlighting, cursor status, save, and save all.
- Syntax highlighting architecture for C, C++, Python, CMake, JSON, Markdown, XML, HTML, CSS, JavaScript, TypeScript, Shell, YAML, TOML, and plain text.
- Bottom tool windows for Terminal, Build, Run, Debug Console, Problems, Output, Packages, and Tests.
- Integrated POSIX PTY terminal on macOS/Linux behind a shared terminal interface.
- CMake project detection and configure/build flow using `build/debug` or `build/release`.
- Python environment discovery for `.venv`, `venv`, `python3`, and `python`.
- Python run support and `.venv` creation.
- Python package install, uninstall, upgrade, details, list, and repository plugin hooks.
- Tool discovery for CMake, Ninja, Make, Python, pip, Git, Clang, GCC, LLDB, and GDB.
- Git repository/branch/status detection through the Git executable.
- Command registry used by shortcuts, menus, and the command palette.
- Persistent application settings in JSON.
- Project run configuration file at `.fourideas/project.json`.
- Platform-correct app data paths through the `AppPaths` service.
- Shared design-system tokens in `src/ui`.
- Basic test target for non-GUI services.

## Screenshots

Screenshots will be added once the macOS app bundle is built on a machine with CMake installed.

## Build Instructions For macOS

Required:

- macOS with Xcode Command Line Tools
- CMake 3.16+
- A C++17 compiler

Optional:

- Ninja
- Python 3
- Git
- LLDB
- clangd or Python language servers for future language-service work

Build:

```sh
cmake -S . -B build
cmake --build build
```

Run with no project to show the welcome screen:

```sh
./build/fourideas.app/Contents/MacOS/fourideas
```

Run with a project:

```sh
./build/fourideas.app/Contents/MacOS/fourideas /path/to/project
```

If CMake is missing, install it and make sure `cmake` is on `PATH`. On macOS with Homebrew:

```sh
brew install cmake
```

## Application Data Paths

fourIDEas never writes application data into `/`.

- macOS config: `~/Library/Application Support/fourIDEas`
- macOS cache: `~/Library/Caches/fourIDEas`
- macOS logs: `~/Library/Logs/fourIDEas`
- Windows config: `%APPDATA%\fourIDEas`
- Linux config: `$XDG_CONFIG_HOME/fourIDEas` or `~/.config/fourIDEas`

Project-shared configuration lives in `.fourideas/project.json` inside the project.

## Architecture Overview

Shared code lives in feature targets:

- `fourideas_core`: paths, settings, files, processes, project models, tools, Git, diagnostics, search, Python, packages
- `fourideas_app`: command registry
- `fourideas_editor`: syntax highlighting
- `fourideas_run`: project run configuration model
- `fourideas_terminal`: terminal interface and POSIX PTY implementation
- `fourideas_native`: platform windowing and native UI

The macOS UI is implemented with AppKit first. Windows and Linux keep native entry points and should grow toward feature parity behind the same shared interfaces.

See also:

- [Design system](docs/design-system.md)
- [UI system](docs/ui-system.md)
- [Platform abstraction](docs/platform-abstraction.md)
- [Terminal](docs/terminal.md)
- [Settings](docs/settings.md)
- [Testing](docs/testing.md)
- [Building](docs/building.md)

## Current Windows/Linux Status

Windows and Linux currently have native shell windows and compile-oriented platform entry points. The full IDE workbench is implemented first on macOS. Shared C++ services are platform-neutral where practical.

## License Notice

This project preserves the existing TheDJStudios Noncommercial Public Source License. See [LICENSE](LICENSE).
