# Design System

fourIDEas now has a shared C++ design system in `src/ui/DesignSystem.*`.

It defines:

- semantic colors for dark and light themes
- typography defaults
- spacing and geometry metrics
- component states
- shared icon labels

The current macOS AppKit backend consumes these tokens through conversion helpers. Windows and Linux should use the same tokens when their workbench renderers are expanded.

Current limitation: the app does not yet have a full custom renderer. AppKit is still the macOS host backend, but hardcoded workbench styling is being moved into shared tokens.
