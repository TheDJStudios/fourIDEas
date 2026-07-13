# Project Format

Project-shared fourIDEas metadata lives in:

```text
.fourideas/project.json
```

Current shape:

```json
{
  "runConfigurations": [
    {
      "name": "Current File",
      "arguments": "",
      "buildBeforeRun": false,
      "useTerminal": false
    }
  ]
}
```

Do not store machine-specific absolute paths here unless unavoidable. User-specific overrides belong in the platform app support directory.
