# UI System

The current UI stack is transitional.

Implemented now:

- shared design tokens in `src/ui`
- AppKit workbench consuming shared tokens
- custom-styled buttons, icon buttons, dropdowns, text fields, activity states, and toolbar states
- a shared icon identifier layer that avoids platform-specific icon names in future code

Target component hierarchy:

- ApplicationShell
- TitleBar
- Toolbar
- ActivityBar
- Sidebar
- EditorTabs
- EditorSurface
- BottomPanel
- RightPanel
- StatusBar
- CommandPalette
- TerminalView

Current limitation: these are not yet all separate retained-mode C++ components. The next step is extracting the macOS workbench layout into a shared platform-neutral model and renderer interface.
