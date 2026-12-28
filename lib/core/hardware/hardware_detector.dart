import 'hardware_profile.dart';
import 'hardware_detector_stub.dart'
    if (dart.library.io) 'hardware_detector_io.dart';

/// Cross-platform detector that inspects the user's device and classifies it
/// into a [DeviceTier] automatically.
class HardwareDetector {
  const HardwareDetector();

  Future<HardwareProfile> detect() => detectPlatformHardware();
}
