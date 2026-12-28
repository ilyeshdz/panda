<p align="center">
  <img src="assets/images/panda_logo.png" alt="Panda logo" width="148" />
</p>

<h1 align="center">Panda</h1>

<p align="center">
  Local, private, open-source AI assistant for macOS.
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-7C4DFF" alt="License: GPL-3.0" /></a>
  <a href="https://github.com/ilyeshdz/Panda/actions/workflows/ci.yml"><img src="https://github.com/ilyeshdz/Panda/actions/workflows/ci.yml/badge.svg" alt="CI" /></a>
  <img src="https://img.shields.io/badge/platform-macOS-111827" alt="macOS" />
</p>

---

Panda lets anyone run AI models directly on their Mac without an account, API key, or technical setup. It detects your hardware, guides you through installing the right local models, switches between fast and capable models automatically, and keeps chats, project files, memory, and voice input strictly on your device.

## Features

- **Guided onboarding & Auto mode** — Detects your Mac, recommends the right local models, tracks live downloads, and routes each request between fast and deep models automatically.
- **Projects & isolated memory** — Group conversations into workspaces with custom instructions, authorized local folders, `#` file references, and physically isolated per-project memory.
- **Real-time tools & Activity panel** — Keyless web search (DuckDuckGo + Wikipedia fallback), web page reader, sandboxed Python/JavaScript execution, CSV/JSON analysis, and scoped workspace file tools with live status cards.
- **Thinking mode & rich streaming** — Toggle native reasoning on compatible models (Qwen3) and view Markdown, tables, syntax-highlighted code, and LaTeX equations smoothly as responses stream.
- **Offline voice input** — On-device speech-to-text powered by `whisper.cpp`.
- **Native macOS & accessibility** — Overlay traffic lights, native menu bar, layout-safe `Cmd+` / `Cmd-` / `Cmd+0` zoom, independent chat font sizing, high contrast, reduced motion, minimap jump navigation, and VoiceOver labels.
- **Custom styles** — Personalize tone, length, and detail globally or per project without prompt engineering.

## Screenshots

> Add captures of the home screen, project workspace, LaTeX streaming response, and Activity panel under `docs/screenshots/`.

## Recommended Hardware

| Tier | Memory | Recommended models | Experience |
| --- | --- | --- | --- |
| Basic | 8 GB | Compact fast + router | Everyday chat & quick summaries |
| Standard | 16 GB | Qwen3 4B / 8B | Balanced speed, tools & Thinking |
| Pro | 24 GB+ | Qwen3 8B / 14B | Best reasoning & local coding |

## Channels: Stable vs Canary

- **Stable (`0.1.0`)** — Recommended for everyday use. Bundle ID: `dev.panda.app`.
- **Canary (`0.1.1-canary.1`)** — Early preview builds with an **Experimental** toggle section under **Settings → Advanced**. Bundle ID: `dev.panda.app.canary`.

Stable and Canary use separate storage directories and preferences, so both can be installed side-by-side on the same Mac. See [docs/RELEASING.md](docs/RELEASING.md) for release and signing details.

## Installation & Development

### Download

Grab the latest `.dmg` from [GitHub Releases](https://github.com/ilyeshdz/Panda/releases).

### Build from source

Requires Flutter 3.47+ and Xcode on macOS.

```bash
git clone https://github.com/ilyeshdz/Panda.git
cd Panda
flutter pub get

# Run Stable
flutter run -d macos --dart-define=PANDA_CHANNEL=stable

# Run Canary
flutter run -d macos --dart-define=PANDA_CHANNEL=canary
```

### Verify

```bash
flutter analyze
flutter test
flutter build macos --debug
```

## Contributing

Contributions are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines and development workflow.

## License

Panda is free software licensed under the **GNU General Public License v3.0 (GPL-3.0)**. See [LICENSE](LICENSE) for the full text.
