# AI Providers

The AI assistant panel is optional. fourIDEas must work without any AI provider configured.

Planned provider types:

- OpenAI-compatible HTTP API
- Local Ollama server
- Custom HTTP provider

Secrets must not be stored in project files. Use the operating system keychain where possible.

The current UI supports:

- new chat
- add current file as context
- provider settings entry point
- local transcript area
- disabled/no-provider behavior

Backend generation and diff-application are intentionally separated from the UI.
