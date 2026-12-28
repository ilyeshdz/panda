/// Friendly hardware capability tier used to pick the best local AI models
/// without exposing technical jargon to end users.
enum DeviceTier {
  compact(
    label: 'Compact',
    description: 'Optimized for speed and light memory use.',
  ),
  balanced(
    label: 'Balanced',
    description: 'Great mix of fast replies and strong answers.',
  ),
  standard(
    label: 'Standard',
    description: 'Runs capable everyday and coding models smoothly.',
  ),
  performance(
    label: 'Performance',
    description: 'Ready for the largest and smartest local models.',
  );

  const DeviceTier({required this.label, required this.description});

  final String label;
  final String description;
}

/// Summary of the current device's local AI capabilities.
class HardwareProfile {
  const HardwareProfile({
    required this.totalRamBytes,
    required this.availableRamBytes,
    required this.cpuCores,
    required this.deviceLabel,
    required this.chipName,
    required this.hasGpuAcceleration,
    required this.platformName,
    required this.tier,
  });

  static const int _gib = 1024 * 1024 * 1024;

  final int totalRamBytes;
  final int availableRamBytes;
  final int cpuCores;
  final String deviceLabel;
  final String chipName;
  final bool hasGpuAcceleration;
  final String platformName;
  final DeviceTier tier;

  double get totalRamGb => totalRamBytes / _gib;

  /// Human-friendly one-line description for the setup banner.
  /// Example: `"Apple M2 · 16 GB"`
  String get friendlySummary {
    final roundedGb = totalRamGb.round();
    if (totalRamBytes > 0 && chipName.isNotEmpty) {
      return '$chipName · $roundedGb GB';
    }
    if (totalRamBytes > 0) {
      return '$deviceLabel · $roundedGb GB';
    }
    return deviceLabel;
  }

  /// Pure tier classifier shared across platforms and unit tests.
  static DeviceTier classifyTier({
    required int totalRamBytes,
    required bool hasGpuAcceleration,
    required bool isMobile,
  }) {
    if (isMobile || totalRamBytes < 8 * _gib) {
      return DeviceTier.compact;
    }
    if (totalRamBytes < 16 * _gib) {
      return DeviceTier.balanced;
    }
    if (totalRamBytes < 32 * _gib) {
      return DeviceTier.standard;
    }
    return hasGpuAcceleration ? DeviceTier.performance : DeviceTier.standard;
  }
}
