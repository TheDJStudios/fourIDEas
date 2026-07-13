# Extensions

The first extension format is declarative. Extension code execution is not enabled yet.

Planned manifest:

```json
{
  "id": "example.publisher.extension",
  "name": "Example Extension",
  "version": "0.1.0",
  "author": "Example",
  "description": "Adds commands, file types, themes, or services.",
  "entryPoint": "",
  "minimumIDEVersion": "0.1.0",
  "contributes": {
    "commands": [],
    "fileTypes": [],
    "themes": []
  }
}
```

Security model: fourIDEas must not execute untrusted extension code until permissions, trust prompts, sandboxing, and update provenance are documented and implemented.
