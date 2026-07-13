# Architecture

fourIDEas separates shared IDE behavior from native platform UI.

## Targets

- `fourideas_core`: reusable services for filesystem, process execution, app paths, settings, tool discovery, diagnostics, Git, search, Python environments, and packages.
- `fourideas_app`: command registry used by menus, shortcuts, toolbars, and command palette.
- `fourideas_editor`: editor-domain services such as syntax tokenization.
- `fourideas_run`: persistent project run configuration model.
- `fourideas_terminal`: shared terminal interface with POSIX PTY support on macOS/Linux.
- `fourideas_native`: platform-specific windowing and UI.

## Platform Boundary

Shared services must not include AppKit, Win32, or X11 headers. Platform implementations live under `src/native`.

The intended long-term interfaces are:

- `PlatformWindow`
- `PlatformMenu`
- `PlatformDialog`
- `PlatformTerminal`
- `PlatformKeychain`
- `PlatformFileWatcher`
- `PlatformPaths`

`AppPaths` and `TerminalSession` are the first concrete versions of this direction.
