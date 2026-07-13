# Platform Support

## macOS

Primary implementation target. The current workbench uses native AppKit and shared C++ services.

## Windows

Win32 shell is present. The shared core, app, editor, run, and terminal abstractions are structured so a native Windows workbench can be added without rewriting IDE services.

## Linux

X11 shell is present. POSIX PTY terminal support is available in the shared terminal layer. A full native Linux UI is future work.
