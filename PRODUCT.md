# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users

Primary audience: people considering a local AI assistant for macOS. The website should help them understand panda and download the app.

## Product Purpose

panda is a free, open source AI assistant for macOS. It runs AI models locally, detects Mac hardware to recommend models, and routes requests automatically in Auto mode. Success for this website means helping prospective users understand the product and download it.

## Positioning

panda combines local inference, automatic hardware-aware model recommendations, isolated project workspaces and memory, proactive factual web search, sandboxed tools, and offline voice transcription in a native macOS app.

## Operating Context

Visitors are evaluating an AI assistant for their Mac. They need to understand privacy, setup, model selection, and what the app can do before downloading it. The site also publishes release notes.

## Capabilities and Constraints

- Stable and Canary are separate macOS distribution channels with isolated bundle identifiers and storage.
- The app is licensed under GPL-3.0.
- The website is an Astro static site deployed with GitHub Pages.
- Product capabilities and download links must reflect the repository and published GitHub releases.
- No pricing, customer counts, testimonials, or external customer logos are documented; do not invent them.

## Brand Commitments

- Use lowercase `panda` and `panda canary` in user-facing copy.
- The product is local-first, privacy-focused, and open source.
- The current logo and product screenshots are in `website/public/assets/`.
- The user has asked to preserve the website's current visual direction and make improvements within it.

## Evidence on Hand

- Product capabilities and positioning: `README.md`.
- Stable and Canary distribution details: `docs/RELEASING.md` and `README.md`.
- Product screenshots and logos: `website/public/assets/`.
- No testimonials, customer logos, or independently verified usage metrics are available.

## Product Principles

- Keep conversations, project files, memory, and voice input on the user's device.
- Make local models approachable without requiring users to understand model internals first.
- Keep project context isolated when users choose that mode.
- Make product claims traceable to real capabilities and published releases.
