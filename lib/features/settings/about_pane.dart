import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../app/widgets/ai_gradient.dart';
import '../../core/config/app_channel.dart';

final _packageInfoProvider = FutureProvider<PackageInfo?>((ref) async {
  try {
    return await PackageInfo.fromPlatform();
  } catch (_) {
    return null;
  }
});

/// Minimal, focused About Panda view featuring the Panda logo prominently,
/// app name, dynamic version, license, and project links.
class AboutPane extends ConsumerWidget {
  const AboutPane({super.key});

  static const _githubUrl = 'https://github.com/ilyeshdz/Panda';
  static const _issuesUrl = 'https://github.com/ilyeshdz/Panda/issues/new';
  static const _releasesUrl = 'https://github.com/ilyeshdz/Panda/releases';
  static const _contributingUrl =
      'https://github.com/ilyeshdz/Panda/blob/main/CONTRIBUTING.md';

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final pkgAsync = ref.watch(_packageInfoProvider);
    final channel = AppChannel.current;

    final versionText = pkgAsync.value != null
        ? 'Version ${pkgAsync.value!.version} (${pkgAsync.value!.buildNumber})'
        : 'Version 0.1.0';

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const PandaLogoMark(key: Key('about_panda_logo'), size: 84),
              const SizedBox(height: 18),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    channel.displayName,
                    style: theme.textTheme.h2.copyWith(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                    ),
                  ),
                  if (channel.isCanary) ...[
                    const SizedBox(width: 8),
                    const ShadBadge.secondary(
                      padding: EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      child: Text('Canary', style: TextStyle(fontSize: 10.5)),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              Text(
                versionText,
                style: theme.textTheme.muted.copyWith(fontSize: 13),
              ),
              const SizedBox(height: 10),
              Text(
                'Local, private, open-source AI assistant for macOS.',
                textAlign: TextAlign.center,
                style: theme.textTheme.small.copyWith(
                  fontSize: 13.5,
                  color: theme.colorScheme.mutedForeground,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: surfaces.sidebar,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: surfaces.hairline),
                ),
                child: Text(
                  'GNU General Public License v3.0 (GPL-3.0)',
                  style: theme.textTheme.muted.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  ShadButton.outline(
                    size: ShadButtonSize.sm,
                    leading: const Icon(LucideIcons.code, size: 14),
                    onPressed: () => _open(_githubUrl),
                    child: const Text('GitHub'),
                  ),
                  ShadButton.outline(
                    size: ShadButtonSize.sm,
                    leading: const Icon(LucideIcons.tag, size: 14),
                    onPressed: () => _open(_releasesUrl),
                    child: const Text('Releases'),
                  ),
                  ShadButton.outline(
                    size: ShadButtonSize.sm,
                    leading: const Icon(LucideIcons.bug, size: 14),
                    onPressed: () => _open(_issuesUrl),
                    child: const Text('Report a bug'),
                  ),
                  ShadButton.outline(
                    size: ShadButtonSize.sm,
                    leading: const Icon(LucideIcons.bookOpen, size: 14),
                    onPressed: () => _open(_contributingUrl),
                    child: const Text('Contributing'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
