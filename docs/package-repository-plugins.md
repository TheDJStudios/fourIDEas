# fourIDEas Package Repository Plugins

fourIDEas supports Python-based package repository plugins without embedding Python into the C++ application. The IDE discovers scripts, then runs them with the active Python interpreter for the current project.

## Locations

Project-local repositories:

```text
<project>/.fourideas/package_repositories/*.py
```

User repositories are stored under the platform app data directory:

```text
<app config>/package_metadata/package_repositories/*.py
```

Examples:

```text
macOS: ~/Library/Application Support/fourIDEas/package_metadata/package_repositories/*.py
Windows: %APPDATA%/fourIDEas/package_metadata/package_repositories/*.py
Linux: ~/.config/fourIDEas/package_metadata/package_repositories/*.py
```

## Install Command

The current protocol is intentionally small:

```sh
python repo_plugin.py install <package>
```

The plugin should exit with `0` on success and a nonzero code on failure. Anything printed to stdout or stderr is shown in the fourIDEas console.

## Minimal Plugin

```python
import subprocess
import sys

def install(package):
    return subprocess.call([sys.executable, "-m", "pip", "install", package])

if __name__ == "__main__":
    if len(sys.argv) < 3 or sys.argv[1] != "install":
        print("expected: install <package>")
        sys.exit(2)
    sys.exit(install(sys.argv[2]))
```

Repository plugins can translate any package syntax they want before installing. For example, a plugin could accept `vendor:package@channel`, resolve that against a private index file, then call `pip`, download a wheel, or run another repository-specific installer.
