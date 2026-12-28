import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../core/config/app_channel.dart';
import '../features/chat/chat_shell.dart';
import '../features/settings/settings_providers.dart';
import 'theme.dart';

class InlineAiApp extends ConsumerWidget {
  const InlineAiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);

    return ShadApp(
      title: AppChannel.current.displayName,
      debugShowCheckedModeBanner: false,
      themeMode: settings.themeMode,
      theme: InlineAiTheme.light(highContrast: settings.highContrast),
      darkTheme: InlineAiTheme.dark(highContrast: settings.highContrast),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(settings.uiScale),
            disableAnimations: media.disableAnimations || settings.reducedMotion,
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const ChatShell(),
    );
  }
}
