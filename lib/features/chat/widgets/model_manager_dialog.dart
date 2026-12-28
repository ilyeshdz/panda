import 'package:flutter/widgets.dart';

import '../../settings/settings_dialog.dart';

/// Opens the unified Settings window directly on the **Models** category.
Future<void> showModelManagerDialog(BuildContext context) {
  return showSettingsDialog(context, initialSection: SettingsSection.models);
}
