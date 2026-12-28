import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../../app/theme.dart';
import '../../../app/widgets/ai_gradient.dart';
import '../../../core/models/ai_model.dart';
import '../../models/model_providers.dart';
import '../../settings/settings_dialog.dart';

/// Guided first-launch onboarding shown when no local AI model is installed yet.
/// Explains hardware readiness, what gets downloaded, and live progress clearly
/// without technical jargon.
class OnboardingView extends ConsumerWidget {
  const OnboardingView({
    super.key,
    required this.onSkip,
  });

  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final profileAsync = ref.watch(hardwareProfileProvider);
    final recommendation = ref.watch(modelRecommendationProvider);
    final downloads = ref.watch(modelDownloadsProvider);
    final batch = downloads.batchProgress;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: Container(
            key: const Key('onboarding_view'),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: surfaces.composer.withValues(alpha: 0.96),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: surfaces.hairline),
              boxShadow: [
                BoxShadow(
                  color: surfaces.composerShadow,
                  blurRadius: 28,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: PandaLogoMark(size: 56)),
                const SizedBox(height: 16),
                Text(
                  'Welcome to panda',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.h2.copyWith(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'panda runs AI directly on your Mac so your chats, files, and voice stay private. No model is installed yet.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.muted.copyWith(
                    fontSize: 13.5,
                    height: 1.48,
                  ),
                ),
                const SizedBox(height: 18),
                if (batch != null) ...[
                  Container(
                    key: const Key('onboarding_download_progress'),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: surfaces.sidebar,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: surfaces.hairline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const AiActivityOrb(size: 10),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                'Downloading model…',
                                style: theme.textTheme.small.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              '${batch.percent}%',
                              style: theme.textTheme.small.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${batch.statusMessage} (Step ${batch.currentStep} of ${batch.totalSteps})',
                          style: theme.textTheme.muted.copyWith(fontSize: 12),
                        ),
                        const SizedBox(height: 10),
                        ShadProgress(value: batch.fraction, minHeight: 6),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${ModelDownloadProgress.formatBytes(batch.downloadedBytes)} of '
                                '${ModelDownloadProgress.formatBytes(batch.totalBytes)}'
                                '${batch.etaLabel != null ? ' · ${batch.etaLabel}' : ''}',
                                style: theme.textTheme.muted.copyWith(
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                            ShadButton.ghost(
                              size: ShadButtonSize.sm,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              onPressed: () => ref
                                  .read(modelDownloadsProvider.notifier)
                                  .cancelAllBatchDownloads(),
                              child: const Text('Cancel'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ] else if (recommendation != null) ...[
                  // Hardware readiness banner
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: surfaces.sidebar,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: surfaces.hairline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              LucideIcons.circleCheck,
                              size: 16,
                              color: Color(0xFF16A34A),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                profileAsync.value != null
                                    ? 'Compatible · ${profileAsync.value!.friendlySummary}'
                                    : 'Your Mac is ready for local AI',
                                style: theme.textTheme.small.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            ShadBadge.secondary(
                              child: Text(recommendation.tier.label),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _RecommendedLine(
                          icon: LucideIcons.zap,
                          label: 'Fast everyday assistant',
                          size: recommendation.fastModel.formattedSize,
                        ),
                        const SizedBox(height: 6),
                        _RecommendedLine(
                          icon: LucideIcons.brain,
                          label: 'Deeper thinking assistant',
                          size: recommendation.capableModel.formattedSize,
                        ),
                        const SizedBox(height: 6),
                        _RecommendedLine(
                          icon: LucideIcons.mic,
                          label: 'Offline voice input',
                          size: recommendation.speechModel.formattedSize,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  ShadButton(
                    key: const Key('onboarding_install_recommended'),
                    onPressed: () => ref
                        .read(modelDownloadsProvider.notifier)
                        .downloadRecommendedSetup(recommendation),
                    leading: const Icon(LucideIcons.download, size: 15),
                    child: Flexible(
                      child: Text(
                        'Install recommended (${ModelDownloadProgress.formatBytes(recommendation.totalEstimatedSizeBytes)})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ShadButton.outline(
                    key: const Key('onboarding_quick_start'),
                    onPressed: () => ref
                        .read(modelDownloadsProvider.notifier)
                        .downloadQuickStart(recommendation),
                    child: Text(
                      'Quick start (${recommendation.fastModel.formattedSize})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ShadButton.ghost(
                        size: ShadButtonSize.sm,
                        onPressed: () => showSettingsDialog(
                          context,
                          initialSection: SettingsSection.models,
                        ),
                        child: const Text('Choose manually'),
                      ),
                      Text(
                        '·',
                        style: theme.textTheme.muted,
                      ),
                      ShadButton.ghost(
                        size: ShadButtonSize.sm,
                        onPressed: onSkip,
                        child: const Text('Explore first'),
                      ),
                    ],
                  ),
                ] else ...[
                  const Center(child: ShadProgress(minHeight: 4)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecommendedLine extends StatelessWidget {
  const _RecommendedLine({
    required this.icon,
    required this.label,
    required this.size,
  });

  final IconData icon;
  final String label;
  final String size;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    return Row(
      children: [
        Icon(icon, size: 13.5, color: theme.colorScheme.mutedForeground),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.small.copyWith(fontSize: 12.5),
          ),
        ),
        Text(
          size,
          style: theme.textTheme.muted.copyWith(fontSize: 12),
        ),
      ],
    );
  }
}
