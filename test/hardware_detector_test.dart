import 'package:flutter_test/flutter_test.dart';
import 'package:inline_ai/core/hardware/hardware_profile.dart';
import 'package:inline_ai/core/models/model_catalog.dart';

const int _gib = 1024 * 1024 * 1024;

HardwareProfile _profileFor({
  required int ramGb,
  bool gpu = false,
  bool mobile = false,
}) {
  final bytes = ramGb * _gib;
  return HardwareProfile(
    totalRamBytes: bytes,
    availableRamBytes: bytes ~/ 2,
    cpuCores: 8,
    deviceLabel: mobile ? 'Phone' : 'Computer',
    chipName: 'Test Chip',
    hasGpuAcceleration: gpu,
    platformName: mobile ? 'ios' : 'macos',
    tier: HardwareProfile.classifyTier(
      totalRamBytes: bytes,
      hasGpuAcceleration: gpu,
      isMobile: mobile,
    ),
  );
}

void main() {
  group('HardwareProfile.classifyTier', () {
    test('classifies mobile devices as compact even with higher RAM', () {
      expect(
        HardwareProfile.classifyTier(
          totalRamBytes: 12 * _gib,
          hasGpuAcceleration: true,
          isMobile: true,
        ),
        DeviceTier.compact,
      );
    });

    test('classifies <8 GB desktop as compact', () {
      expect(
        HardwareProfile.classifyTier(
          totalRamBytes: 6 * _gib,
          hasGpuAcceleration: false,
          isMobile: false,
        ),
        DeviceTier.compact,
      );
    });

    test('classifies 8-15 GB desktop as balanced', () {
      expect(
        HardwareProfile.classifyTier(
          totalRamBytes: 8 * _gib,
          hasGpuAcceleration: true,
          isMobile: false,
        ),
        DeviceTier.balanced,
      );
      expect(
        HardwareProfile.classifyTier(
          totalRamBytes: 12 * _gib,
          hasGpuAcceleration: false,
          isMobile: false,
        ),
        DeviceTier.balanced,
      );
    });

    test('classifies 16-31 GB desktop as standard', () {
      expect(
        HardwareProfile.classifyTier(
          totalRamBytes: 16 * _gib,
          hasGpuAcceleration: true,
          isMobile: false,
        ),
        DeviceTier.standard,
      );
      expect(
        HardwareProfile.classifyTier(
          totalRamBytes: 24 * _gib,
          hasGpuAcceleration: true,
          isMobile: false,
        ),
        DeviceTier.standard,
      );
    });

    test('classifies 32+ GB desktop with GPU as performance', () {
      expect(
        HardwareProfile.classifyTier(
          totalRamBytes: 32 * _gib,
          hasGpuAcceleration: true,
          isMobile: false,
        ),
        DeviceTier.performance,
      );
      expect(
        HardwareProfile.classifyTier(
          totalRamBytes: 32 * _gib,
          hasGpuAcceleration: false,
          isMobile: false,
        ),
        DeviceTier.standard,
      );
    });
  });

  group('ModelCatalog.recommendFor', () {
    test('returns distinct valid recommendations for every tier', () {
      final compact = ModelCatalog.recommendFor(_profileFor(ramGb: 4));
      final balanced = ModelCatalog.recommendFor(_profileFor(ramGb: 8));
      final standard = ModelCatalog.recommendFor(
        _profileFor(ramGb: 16, gpu: true),
      );
      final perf = ModelCatalog.recommendFor(_profileFor(ramGb: 64, gpu: true));

      expect(compact.fastModel.id, 'qwen3-1.7b');
      expect(compact.capableModel.id, 'qwen3-4b');
      expect(compact.speechModel.id, 'whisper-tiny');

      expect(balanced.fastModel.id, 'qwen3-4b');
      expect(balanced.capableModel.id, 'qwen3-8b');
      expect(balanced.speechModel.id, 'whisper-base');

      expect(standard.routerModel.id, 'qwen2.5-0.5b');
      expect(standard.fastModel.id, 'qwen3-4b');
      expect(standard.capableModel.id, 'qwen3-8b');

      expect(perf.fastModel.id, 'qwen3-8b');
      expect(perf.capableModel.id, 'qwen3-14b');
      expect(perf.speechModel.id, 'whisper-small');
    });
  });
}
