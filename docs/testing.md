# Testing

CMake test target:

```sh
cmake -S . -B build
cmake --build build
ctest --test-dir build
```

Current test executable:

- `fourideas_basic_tests`

It covers:

- design-system creation
- settings JSON serialization
- command registry dispatch
- compiler diagnostic parsing

Manual QA checklist:

- Launch with no project: welcome screen appears.
- Open Project: explorer populates or shows an empty/error state.
- New File: creates a file in the project and opens it.
- Edit file: autosave writes every change.
- Run Python: runs active `.py` file when Python is detected.
- Packages: list/install/uninstall/upgrade run in the selected Python environment.
- Create `.venv`: creates a project `.venv`.
- Import Venv: stores `.fourideas/python-interpreter.txt`.
- Terminal: starts in the project root and accepts input.
- Build: disabled unless CMake exists and `CMakeLists.txt` is present.
- Debug: disabled unless a debugger backend is available.
