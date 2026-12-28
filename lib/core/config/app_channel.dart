/// Distribution channel separating **Panda** (Stable) and **Panda Canary**
/// (development pre-release) so both can be installed side-by-side with
/// isolated preferences, memories, models, and conversations.
enum AppChannel {
  stable(
    id: 'stable',
    displayName: 'Panda',
    bundleId: 'dev.panda.app',
    storageSubdir: 'panda',
    prefsPrefix: 'panda_stable_',
    releaseBadge: 'Stable',
  ),
  canary(
    id: 'canary',
    displayName: 'Panda Canary',
    bundleId: 'dev.panda.app.canary',
    storageSubdir: 'panda_canary',
    prefsPrefix: 'panda_canary_',
    releaseBadge: 'Canary',
  );

  const AppChannel({
    required this.id,
    required this.displayName,
    required this.bundleId,
    required this.storageSubdir,
    required this.prefsPrefix,
    required this.releaseBadge,
  });

  final String id;
  final String displayName;
  final String bundleId;
  final String storageSubdir;
  final String prefsPrefix;
  final String releaseBadge;

  bool get isCanary => this == AppChannel.canary;

  static const String _rawChannel = String.fromEnvironment(
    'PANDA_CHANNEL',
    defaultValue: 'stable',
  );

  static AppChannel fromName(String value) {
    return value.toLowerCase().trim() == 'canary'
        ? AppChannel.canary
        : AppChannel.stable;
  }

  static AppChannel get current => fromName(_rawChannel);
}
