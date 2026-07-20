# Terminal

The terminal layer is defined by `TerminalSession`.

Current behavior:

- macOS/Linux use a POSIX PTY through `forkpty`
- terminal starts in the project root when a project is open
- interrupt sends SIGINT
- output is displayed in the Terminal tool window

Current limitations:

- no full terminal emulator yet
- ANSI escape handling is stripped for readability instead of rendered
- interactive cursor movement, alternate screen, mouse reporting, and rich scrollback are not complete
- Windows ConPTY backend is a stub

The UI must not represent this as a complete terminal emulator until ANSI rendering and interactive control handling are implemented.
