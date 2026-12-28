# Contributing to Inline AI

Thank you for helping make local AI simple, private, and accessible to everyone.

## Principles

Every change should reinforce Inline AI's core goals:

- **Zero jargon by default** — Users should never need to understand quantization, context windows, RAM budgets, or model formats to chat.
- **Local-first & privacy-preserving** — Core chat, model routing, file context, and speech-to-text must run entirely on the user's device without requiring accounts or external APIs.
- **Lightweight & cross-platform** — Prefer established open-source libraries over custom infrastructure, and avoid heavy animations or unnecessary dependencies.
- **Accessible** — Maintain keyboard navigation, semantic labels, clear focus states, and strong contrast in both light and dark themes.

## Development Workflow

1. Fork the repository and create a branch from `main`.
2. Install dependencies:
   ```bash
   flutter pub get
   ```
3. Run static analysis and tests before opening a pull request:
   ```bash
   flutter analyze
   flutter test
   ```
4. Keep pull requests focused and include tests for new domain logic or UI interactions.

## Architecture Overview

- `lib/core/hardware/` — Cross-platform hardware detection and tier classification.
- `lib/core/models/` — Curated open-weight model catalog, recommendations, and download manager.
- `lib/core/inference/` — `llama.cpp` inference adapter (`llamadart`) and the `AutoModelRouter`.
- `lib/core/speech/` — Local on-device speech-to-text adapter (`whisper_ggml` + `record`).
- `lib/core/context/` — Attachments, `@` mention parser, built-in actions, and local file/folder reader.
- `lib/features/conversations/` — Local JSON conversation persistence and Riverpod state.
- `lib/features/models/` — Hardware, recommendation, selection, and download providers.
- `lib/features/chat/` — Minimal `shadcn_ui` chat interface, right-side history sidebar, composer, `@` menu, and model manager.

## License

Inline AI is licensed under the **GNU General Public License v3.0 (GPL-3.0)**. By contributing to this repository, you agree that your contributions will be licensed under the same terms. See [LICENSE](LICENSE) for the full text.
