# Releasing panda (macOS)

**panda** ships two independent distribution channels using Semantic Versioning:

| Channel | Tag pattern | App name | Bundle ID | Storage folder | Experimental flags |
| --- | --- | --- | --- | --- | --- |
| **Stable** | `v0.1.0` | `panda` | `dev.panda.app` | `panda` | Hidden |
| **Canary** | `v0.1.1-canary.1` | `panda canary` | `dev.panda.app.canary` | `panda_canary` | Visible in Settings → Advanced |

Because the bundle identifier, storage directory, and preference key prefix (`panda_stable_` vs `panda_canary_`) are completely isolated, both channels can be installed and run side-by-side on the same Mac.

## Semi-automatic release workflow

Releases are triggered manually by a maintainer from **GitHub Actions → Release (Stable + Canary)** (`.github/workflows/release.yml`):

1. Choose `bump`:
   - `auto` — inspects Conventional Commits since the last stable `vX.Y.Z` tag (`BREAKING CHANGE` / `!:` → major, `feat:` → minor, otherwise → patch).
   - Or force `patch`, `minor`, or `major`.
2. Toggle `release_canary` (enabled by default) to build and publish **both** Stable and Canary in one run.
3. The workflow runs `flutter analyze` and `flutter test`, runs `scripts/bump_version.py`, updates `pubspec.yaml` and `CHANGELOG.md`, commits `chore(release): vX.Y.Z`, pushes tags, packages `.dmg` + `.zip` + `SHA256SUMS.txt` for both channels, and publishes both GitHub Releases with the generated changelog notes.

You can preview the next bump locally anytime:

```bash
python3 scripts/bump_version.py --dry-run
```

## Code signing & notarization (optional secrets)

Without Apple Developer secrets configured, CI produces **ad-hoc signed** builds so releases succeed immediately. On first launch, users may need:

```bash
xattr -cr "/Applications/panda.app"
```

To enable Developer ID signing and notarization, add these secrets under **Settings → Secrets and variables → Actions**:

- `MACOS_CERTIFICATE`: Base64-encoded `.p12` Developer ID Application certificate (`base64 -i cert.p12 | pbcopy`).
- `MACOS_CERTIFICATE_PWD`: Password for the `.p12` file.
- `MACOS_SIGN_IDENTITY`: Full identity string, e.g. `Developer ID Application: Your Name (TEAMID)`.
- `KEYCHAIN_PASSWORD`: Random password used for the temporary CI keychain.
- `APPLE_ID`: Apple ID email for `notarytool`.
- `APPLE_TEAM_ID`: 10-character Apple Developer Team ID.
- `APPLE_APP_SPECIFIC_PASSWORD`: App-specific password generated at appleid.apple.com.
