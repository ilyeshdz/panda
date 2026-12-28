import 'hardware_profile.dart';

Future<HardwareProfile> detectPlatformHardware() async {
  return const HardwareProfile(
    totalRamBytes: 4 * 1024 * 1024 * 1024,
    availableRamBytes: 2 * 1024 * 1024 * 1024,
    cpuCores: 2,
    deviceLabel: 'Web browser',
    chipName: 'Browser',
    hasGpuAcceleration: false,
    platformName: 'web',
    tier: DeviceTier.compact,
  );
}
