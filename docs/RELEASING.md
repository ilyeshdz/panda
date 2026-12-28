# Releasing Panda (macOS)

Panda ships two independent distribution channels using Semantic Versioning:

| Channel | Tag pattern | App name | Bundle ID | Storage folder | Experimental flags |
| --- | --- | --- | --- | --- | --- |
| **Stable** | `v0.1.0` | `Panda` | `dev.panda.app` | `panda` | Hidden |
| **Canary** | `v0.1.1-canary.1` | `Panda Canary` | `dev.panda.app.canary` | `panda_canary` | Visible in Settings → Advanced |

Because the bundle identifier, storage directory, and preference key prefix (`panda_stable_` vs `panda_canary_`) are completely isolated, both channels can be installed and run side-by-side on the same Mac without sharing or overwriting user data.

## Cutting a release

### Stable release

```bash
git tag v0.1.0
git push origin v0.1.0
```

Triggers `.github/workflows/release-stable.yml`, which analyzes, tests, builds with `--dart-define=PANDA_CHANNEL=stable`, packages `Panda-<version>-macOS.dmg`, `Panda-<version>-macOS.zip`, and `SHA256SUMS.txt`, and publishes a GitHub Release with generated notes.

### Canary pre-release

```bash
git tag v0.1.1-canary.1
git push origin v0.1.1-canary.1
```

Triggers `.github/workflows/release-canary.yml`, builds with `--dart-define=PANDA_CHANNEL=canary`, rewrites the bundle metadata to `Panda Canary` / `dev.panda.app.canary`, and publishes a GitHub **Pre-release**.

Both workflows also support manual runs via **Actions → Run workflow**.

## Code signing & notarization (optional secrets)

Without Apple Developer secrets configured, CI produces **ad-hoc signed** builds so releases succeed out of the box. On first launch, users may need to run:

```bash
xattr -cr "/Applications/Panda.app"
```

To enable full Developer ID signing and notarization, add these repository secrets under **Settings → Secrets and variables → Actions**:

- `MACOS_CERTIFICATE`: Base64-encoded `.p12` Developer ID Application certificate (`base64 -i cert.p12 | pbcopy`).
- `MACOS_CERTIFICATE_PWD`: Password for the `.p12` file.
- `MACOS_SIGN_IDENTITY`: Full identity string, e.g. `Developer ID Application: Your Name (TEAMID)`.
- `KEYCHAIN_PASSWORD`: Random password used to create the temporary CI keychain.
- `APPLE_ID`: Apple ID email for `notarytool`.
- `APPLE_TEAM_ID`: 10-character Apple Developer Team ID.
- `APPLE_APP_SPECIFIC_PASSWORD`: App-specific password generated at appleid.apple.com.

## Future auto-updates

To add seamless in-app updates, integrate **Sparkle 2** with two separate appcast XML feeds (`appcast-stable.xml` and `appcast-canary.xml`) hosted on GitHub Releases or GitHub Pages.
