<p align="center">
  <img src="assets/images/panda_logo.png" alt="panda logo" width="148" />
</p>

<h1 align="center">panda</h1>

<p align="center">
  Local, private, open-source AI assistant for macOS.
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-7C4DFF" alt="License: GPL-3.0" /></a>
  <a href="https://github.com/ilyeshdz/panda/actions/workflows/ci.yml"><img src="https://github.com/ilyeshdz/panda/actions/workflows/ci.yml/badge.svg" alt="CI" /></a>
  <a href="https://ilyeshdz.github.io/panda/"><img src="https://img.shields.io/badge/website-live-111827" alt="Website" /></a>
  <img src="https://img.shields.io/badge/platform-macOS-111827" alt="macOS" />
</p>

<p align="center">
  <a href="https://ilyeshdz.github.io/panda/">Website</a> ·
  <a href="https://github.com/ilyeshdz/panda/releases">Downloads</a> ·
  <a href="CHANGELOG.md">Changelog</a> ·
  <a href="docs/RELEASING.md">Releasing</a>
</p>

---

<p align="center">
  <img src="docs/screenshots/hero-chat.png" alt="panda macOS app with LaTeX equations, Python sandbox, web search sources, and Activity panel" width="100%" />
</p>

**panda** lets anyone run AI models directly on their Mac without an account, API key, or technical setup. It detects your hardware, guides you through installing the right local models, switches between fast and capable models automatically, verifies factual questions on the web, and keeps chats, project files, memory, and voice input strictly on your device.

## Features

- **Guided onboarding & Auto mode** — Detects your Mac, recommends local models, tracks live downloads, and routes each request between fast and deep models automatically.
- **Projects & isolated memory** — Group conversations into clear workspaces with custom instructions, authorized local folders, `#` file autocomplete, default project selection, and physically isolated per-project memory.
- **Proactive web search & sandboxed tools** — Automatically searches DuckDuckGo (with Wikipedia fallback) for factual and entity queries, reads web pages, executes Python/JavaScript in an isolated sandbox, and analyzes CSV/JSON tables with real-time status cards.
- **Thinking mode, LaTeX & Geist typography** — Native reasoning toggle on Qwen3 models, crisp **Geist** & **Geist Mono** fonts, streaming Markdown, tables, syntax-highlighted code, and full `$` / `$$` LaTeX math rendering.
- **Offline voice input** — On-device speech-to-text powered by `whisper.cpp`.
- **Native macOS & accessibility** — Overlay traffic lights, native right-click context menus, menu bar integration, layout-safe `Cmd+` / `Cmd-` / `Cmd+0` zoom, independent chat font sizing, high contrast, reduced motion, minimap jump rail, and VoiceOver labels.

## Screenshots

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/home.png" alt="panda home screen" /></td>
    <td width="50%"><img src="docs/screenshots/project-workspace.png" alt="panda isolated project workspace" /></td>
  </tr>
  <tr>
    <td align="center"><sub>Clean home composer with Auto mode</sub></td>
    <td align="center"><sub>Isolated project workspace</sub></td>
  </tr>
  <tr>
    <td colspan="2"><img src="docs/screenshots/settings.png" alt="panda settings with default project selector" /></td>
  </tr>
  <tr>
    <td colspan="2" align="center"><sub>Settings with subtle blur and Default project configuration</sub></td>
  </tr>
</table>

## Recommended Hardware

| Tier | Memory | Recommended models | Experience |
| --- | --- | --- | --- |
| Basic | 8 GB | Compact fast + router | Everyday chat & quick summaries |
| Standard | 16 GB | Qwen3 4B / 8B | Balanced speed, tools & Thinking |
| Pro | 24 GB+ | Qwen3 8B / 14B | Best reasoning & local coding |

## Channels: Stable vs Canary

- **Stable (`0.1.0`)** — Recommended for everyday use. Bundle ID: `dev.panda.app`.
- **Canary (`0.1.1-canary.1`)** — Early preview builds exposing the **Experimental** section under **Settings → Advanced**. Bundle ID: `dev.panda.app.canary`.

Stable and Canary use separate storage directories and preference prefixes, so both install cleanly side-by-side. Releases are driven from Conventional Commits via `CHANGELOG.md`, `scripts/bump_version.py`, and `.github/workflows/release.yml` — see [docs/RELEASING.md](docs/RELEASING.md).

## Installation & Development

```bash
git clone https://github.com/ilyeshdz/panda.git
cd panda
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
flutter build macos --debug --dart-define=PANDA_CHANNEL=stable
```

## Contributing

Contributions are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) and [AGENTS.md](AGENTS.md) for guidelines and architecture notes.

## License

**panda** is free software licensed under the **GNU General Public License v3.0 (GPL-3.0)**. See [LICENSE](LICENSE) for the full text.
