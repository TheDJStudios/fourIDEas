# Platform Abstraction

Shared logic must not depend on AppKit, Win32, or X11.

Current shared services:

- app paths
- settings
- process execution
- tool discovery
- project tree loading
- file operations
- Git status
- search
- Python environments
- packages
- run configuration model
- design system
- POSIX terminal session interface

Platform-specific code remains responsible for:

- window creation
- native file dialogs
- clipboard
- PTY backend
- menus
- notifications
- file watching
- credential/keychain storage
- accessibility hooks

Current limitation: Windows and Linux still show native shell windows rather than the full shared workbench.
