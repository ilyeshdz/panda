import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';

import 'hardware_profile.dart';

const int _gib = 1024 * 1024 * 1024;

Future<HardwareProfile> detectPlatformHardware() async {
  if (Platform.isMacOS) {
    return _detectMacOS();
  }
  if (Platform.isLinux) {
    return _detectLinux();
  }
  if (Platform.isWindows) {
    return _detectWindows();
  }
  if (Platform.isIOS) {
    return _detectIOS();
  }
  if (Platform.isAndroid) {
    return _detectAndroid();
  }
  return _fallbackProfile(Platform.operatingSystem);
}

Future<HardwareProfile> _detectMacOS() async {
  final memResult = await _safeRun('sysctl', ['-n', 'hw.memsize']);
  final cpuResult = await _safeRun('sysctl', [
    '-n',
    'machdep.cpu.brand_string',
  ]);

  final totalRam = int.tryParse(memResult?.trim() ?? '') ?? (8 * _gib);
  final chipName = _cleanChipName(cpuResult?.trim() ?? 'Mac');
  final isAppleSilicon =
      chipName.toLowerCase().contains('apple') || Platform.version.contains('arm64');

  final tier = HardwareProfile.classifyTier(
    totalRamBytes: totalRam,
    hasGpuAcceleration: isAppleSilicon,
    isMobile: false,
  );

  return HardwareProfile(
    totalRamBytes: totalRam,
    availableRamBytes: (totalRam * 0.65).round(),
    cpuCores: Platform.numberOfProcessors,
    deviceLabel: 'Mac',
    chipName: chipName,
    hasGpuAcceleration: isAppleSilicon,
    platformName: 'macos',
    tier: tier,
  );
}

Future<HardwareProfile> _detectLinux() async {
  var totalRam = 8 * _gib;
  var availableRam = 4 * _gib;
  var chipName = 'Linux CPU';

  try {
    final meminfo = await File('/proc/meminfo').readAsLines();
    for (final line in meminfo) {
      if (line.startsWith('MemTotal:')) {
        totalRam = _parseProcMemKb(line) * 1024;
      } else if (line.startsWith('MemAvailable:')) {
        availableRam = _parseProcMemKb(line) * 1024;
      }
    }
  } catch (_) {}

  try {
    final cpuinfo = await File('/proc/cpuinfo').readAsLines();
    for (final line in cpuinfo) {
      if (line.startsWith('model name')) {
        final idx = line.indexOf(':');
        if (idx != -1) {
          chipName = _cleanChipName(line.substring(idx + 1).trim());
          break;
        }
      }
    }
  } catch (_) {}

  var hasGpu = false;
  try {
    final dri = Directory('/dev/dri');
    if (await dri.exists()) {
      hasGpu = await dri.list().any((e) => e.path.contains('renderD'));
    }
    if (!hasGpu) {
      final nvidia = await _safeRun('nvidia-smi', ['-L']);
      hasGpu = nvidia != null && nvidia.trim().isNotEmpty;
    }
  } catch (_) {}

  final tier = HardwareProfile.classifyTier(
    totalRamBytes: totalRam,
    hasGpuAcceleration: hasGpu,
    isMobile: false,
  );

  return HardwareProfile(
    totalRamBytes: totalRam,
    availableRamBytes: availableRam,
    cpuCores: Platform.numberOfProcessors,
    deviceLabel: 'Linux computer',
    chipName: chipName,
    hasGpuAcceleration: hasGpu,
    platformName: 'linux',
    tier: tier,
  );
}

Future<HardwareProfile> _detectWindows() async {
  final memOutput = await _safeRun('powershell', [
    '-NoProfile',
    '-Command',
    '(Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory',
  ]);
  final cpuOutput = await _safeRun('powershell', [
    '-NoProfile',
    '-Command',
    '(Get-CimInstance Win32_Processor | Select-Object -First 1).Name',
  ]);

  final totalRam = int.tryParse(memOutput?.trim() ?? '') ?? (8 * _gib);
  final chipName = _cleanChipName(cpuOutput?.trim() ?? 'Windows PC');

  final tier = HardwareProfile.classifyTier(
    totalRamBytes: totalRam,
    hasGpuAcceleration: false,
    isMobile: false,
  );

  return HardwareProfile(
    totalRamBytes: totalRam,
    availableRamBytes: (totalRam * 0.6).round(),
    cpuCores: Platform.numberOfProcessors,
    deviceLabel: 'Windows PC',
    chipName: chipName,
    hasGpuAcceleration: false,
    platformName: 'windows',
    tier: tier,
  );
}

Future<HardwareProfile> _detectIOS() async {
  String label = 'iPhone';
  try {
    final info = await DeviceInfoPlugin().iosInfo;
    label = info.name.isNotEmpty ? info.name : info.model;
  } catch (_) {}

  const estimatedRam = 6 * _gib;
  return HardwareProfile(
    totalRamBytes: estimatedRam,
    availableRamBytes: (estimatedRam * 0.5).round(),
    cpuCores: Platform.numberOfProcessors,
    deviceLabel: label,
    chipName: label,
    hasGpuAcceleration: true,
    platformName: 'ios',
    tier: HardwareProfile.classifyTier(
      totalRamBytes: estimatedRam,
      hasGpuAcceleration: true,
      isMobile: true,
    ),
  );
}

Future<HardwareProfile> _detectAndroid() async {
  String label = 'Android device';
  try {
    final info = await DeviceInfoPlugin().androidInfo;
    final model = info.model.trim();
    if (model.isNotEmpty) {
      label = model;
    }
  } catch (_) {}

  const estimatedRam = 6 * _gib;
  return HardwareProfile(
    totalRamBytes: estimatedRam,
    availableRamBytes: (estimatedRam * 0.5).round(),
    cpuCores: Platform.numberOfProcessors,
    deviceLabel: label,
    chipName: label,
    hasGpuAcceleration: false,
    platformName: 'android',
    tier: HardwareProfile.classifyTier(
      totalRamBytes: estimatedRam,
      hasGpuAcceleration: false,
      isMobile: true,
    ),
  );
}

HardwareProfile _fallbackProfile(String platformName) {
  return HardwareProfile(
    totalRamBytes: 8 * _gib,
    availableRamBytes: 4 * _gib,
    cpuCores: Platform.numberOfProcessors,
    deviceLabel: 'This device',
    chipName: '',
    hasGpuAcceleration: false,
    platformName: platformName,
    tier: DeviceTier.compact,
  );
}

int _parseProcMemKb(String line) {
  final match = RegExp(r'\d+').firstMatch(line);
  return int.tryParse(match?.group(0) ?? '') ?? 0;
}

String _cleanChipName(String raw) {
  return raw.replaceAll(RegExp(r'\s+'), ' ').trim();
}

Future<String?> _safeRun(String executable, List<String> args) async {
  try {
    final result = await Process.run(executable, args);
    if (result.exitCode == 0) {
      return result.stdout?.toString();
    }
  } catch (_) {}
  return null;
}
