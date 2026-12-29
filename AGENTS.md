# AGENTS.md

Guidelines for coding agents and contributors working on **panda**.

## Overview

**panda** is a local-first, privacy-focused, open-source (GPL-3.0) AI assistant for macOS built with Flutter. It detects device hardware, recommends local models, routes requests automatically in `Auto` mode, runs sandboxed tools and proactive factual web search, supports isolated project workspaces, and ships a static marketing site deployed to GitHub Pages.

- **Repository:** `https://github.com/ilyeshdz/panda`
- **Website:** `https://ilyeshdz.github.io/panda/`
- **License:** GPL-3.0 (never introduce GPL-incompatible dependencies)
- **Dart package name:** `inline_ai` (retained internally in `pubspec.yaml` to avoid import churn)

## Repository Map

```text
lib/
  app/
    app.dart                  # ShadApp root, theming, zoom/reduced-motion MediaQuery
    theme.dart                # InlineAiTheme (Geist / GeistMono) & SurfaceTokens
    demo_seed.dart            # Web-only screenshot/demo seed (?demo=home|chat|project|settings)
    widgets/                  # Reusable UI primitives (PandaToolbarButton, panda_context_menu, ai_gradient, shimmer_status)
  core/
    config/app_channel.dart   # Stable ('panda') vs Canary ('panda canary') isolation
    context/                  # Attachments, context reader, WorkspaceFileIndex (# mentions)
    events/                   # Structured GenerationEvent types
    hardware/                 # Local RAM/CPU/GPU detection & tier classification
    inference/                # InferenceEngine, LlamadartEngine, AutoModelRouter, stream smoothing
    memory/                   # Physically isolated global vs per-project memory stores
    models/                   # ModelCatalog (Qwen3, Qwen2.5, SmolLM2, Whisper) & downloads
    platform/                 # Native macOS overlay traffic lights & menu bar bridge
    speech/                   # Offline whisper.cpp transcription & PCM16 WAV encoder
    tools/                    # ToolRegistry, ToolOrchestrator, built-in tools (web, code, workspace files, memory)
  features/
    chat/                     # ChatShell, ComposerBar, ConversationSidebar, MessageList, PandaMarkdownView, MessageMinimap, OnboardingView, ActivityPanel
    conversations/            # Conversation models, repositories, ChatController
    models/                   # Riverpod download & selection state
    projects/                 # Project models, repositories, ProjectDialog
    settings/                 # SettingsDialog, styles, memory, Canary-only Experimental flags, AboutPane
scripts/
  bump_version.py             # Conventional Commits version bump & CHANGELOG generator
website/                      # Astro + Tailwind v4 site (landing page and automatic GitHub release changelog) deployed to GitHub Pages
docs/
  RELEASING.md                # Release process, channels, signing & notarization guide
  screenshots/                # Retina app screenshots used by README and website
.github/workflows/
  ci.yml                      # macOS analyze, test, and debug build on push/PR
  release.yml                 # Manual semi-automatic Stable + Canary release workflow
  pages.yml                   # GitHub Pages deployment for website/
```

## Design System & UX Rules

- **Typography:** Always use **Geist** for UI/body text and **Geist Mono** for code, logs, and technical identifiers. Both fonts are bundled offline under `assets/fonts/`.
- **Branding:** Always use lowercase **`panda`** (and **`panda canary`** for Canary builds) in user-facing copy. Keep the logo discreet inside the main app and prominent in *About* and the website.
- **Controls:** Reuse `PandaToolbarButton` for toolbar and sidebar icon actions. Keep sidebar conversation and project rows at a fixed `34px` height so hover actions (`AnimatedOpacity` + `IgnorePointer`) never cause vertical layout shift.
- **Context menus:** Use `showPandaContextMenu` for right-click (`onSecondaryTapDown`) and `⋯` menus — left-aligned rows, fixed height, subtle elevation, never centered popover tiles.
- **Settings overlay:** Keep background blur subtle (`sigma: 3.5`, barrier alpha `0x1E000000`).
- **LaTeX & Markdown:** Render assistant output with `PandaMarkdownView` (`gpt_markdown` with `useDollarSignsForLatex: true`, multiline `$$` normalization, and `latexWorkaround`).
- **Flutter 3.50 note:** Import `package:material_ui/material_ui.dart` instead of deprecated `package:flutter/material.dart`.

## Distribution Channels

- **Stable (`--dart-define=PANDA_CHANNEL=stable`):** `panda`, bundle ID `dev.panda.app`, storage subdir `panda`, prefs prefix `panda_stable_`. Experimental section is hidden.
- **Canary (`--dart-define=PANDA_CHANNEL=canary`):** `panda canary`, bundle ID `dev.panda.app.canary`, storage subdir `panda_canary`, prefs prefix `panda_canary_`. Exposes *Settings → Advanced → Experimental*.

## Key Commands

```bash
# Dependencies
flutter pub get

# Static analysis (must be 0 issues)
flutter analyze

# Unit, integration & widget tests
flutter test

# macOS debug build
flutter build macos --debug --dart-define=PANDA_CHANNEL=stable

# Web build
flutter build web --no-tree-shake-icons

# Validate GitHub Actions workflows
actionlint .github/workflows/*.yml

# Preview next version bump & changelog entry without writing files
python3 scripts/bump_version.py --dry-run
```

## Commits & Releases

Use **Conventional Commits** for every commit on `main`:

- `feat:` — new feature (bumps **minor**)
- `fix:` — bug fix (bumps **patch**)
- `feat!:` or `BREAKING CHANGE:` — breaking change (bumps **major**)
- `docs:`, `chore:`, `refactor:`, `test:`, `ci:`, `style:`, `perf:` — maintenance/docs

Releases are triggered manually by a maintainer via **GitHub Actions → Release (Stable + Canary)** (`.github/workflows/release.yml`). The workflow runs tests, computes the next version from Conventional Commits with `scripts/bump_version.py`, updates `pubspec.yaml` and `CHANGELOG.md`, tags both `vX.Y.Z` (Stable) and `vX.Y.(Z+1)-canary.1` (Canary), builds both macOS apps (`.dmg`, `.zip`, `SHA256SUMS.txt`), and publishes both GitHub Releases.

## Verification Checklist Before Pushing

1. `flutter analyze` exits with 0 issues.
2. `flutter test` passes completely (test tools directly, independent of LLMs).
3. `actionlint .github/workflows/*.yml` exits 0 when workflows change.
4. `flutter build macos --debug --dart-define=PANDA_CHANNEL=stable` succeeds.
5. Never commit build outputs, signing certificates, API keys, or temporary scripts.
