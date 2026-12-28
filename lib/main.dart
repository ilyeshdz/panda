import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/demo_seed.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final scenario = activeDemoScenario();
  runApp(
    ProviderScope(
      overrides: scenario == null
          ? const []
          : buildDemoOverrides(scenario).cast(),
      child: const InlineAiApp(),
    ),
  );
}
