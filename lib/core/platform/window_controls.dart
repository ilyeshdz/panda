import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Bridges native macOS window chrome (drag regions, double-click zoom, and
/// native menu bar commands).
class WindowControls {
  WindowControls._();

  static const MethodChannel _channel = MethodChannel('dev.inlineai/window');

  static bool get isMacOSDesktop =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;

  /// Horizontal safe-zone width reserved for overlaid macOS traffic lights.
  static double get trafficLightInset => isMacOSDesktop ? 76.0 : 0.0;

  static Future<void> startDragging() async {
    if (!isMacOSDesktop) return;
    try {
      await _channel.invokeMethod<void>('startDragging');
    } catch (_) {}
  }

  static Future<void> zoom() async {
    if (!isMacOSDesktop) return;
    try {
      await _channel.invokeMethod<void>('zoom');
    } catch (_) {}
  }

  static void registerCommandHandler({
    VoidCallback? onOpenSettings,
    VoidCallback? onOpenAbout,
    VoidCallback? onNewChat,
    VoidCallback? onAttachFile,
    VoidCallback? onToggleSidebar,
    VoidCallback? onToggleActivityPanel,
    VoidCallback? onToggleThinking,
    VoidCallback? onRegenerate,
    VoidCallback? onDeleteConversation,
    VoidCallback? onZoomIn,
    VoidCallback? onZoomOut,
    VoidCallback? onResetZoom,
    ValueChanged<String>? onOpenUrl,
  }) {
    if (!isMacOSDesktop) return;
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'openSettings':
          onOpenSettings?.call();
          break;
        case 'openAbout':
          onOpenAbout?.call();
          break;
        case 'newChat':
          onNewChat?.call();
          break;
        case 'attachFile':
          onAttachFile?.call();
          break;
        case 'toggleSidebar':
          onToggleSidebar?.call();
          break;
        case 'toggleActivityPanel':
          onToggleActivityPanel?.call();
          break;
        case 'toggleThinking':
          onToggleThinking?.call();
          break;
        case 'regenerate':
          onRegenerate?.call();
          break;
        case 'deleteConversation':
          onDeleteConversation?.call();
          break;
        case 'zoomIn':
          onZoomIn?.call();
          break;
        case 'zoomOut':
          onZoomOut?.call();
          break;
        case 'resetZoom':
          onResetZoom?.call();
          break;
        case 'openUrl':
          if (call.arguments is String) onOpenUrl?.call(call.arguments as String);
          break;
      }
    });
  }
}

/// Transparent hit-test region that lets users drag the frameless macOS window
/// or double-click to zoom, just like native macOS apps.
class WindowDragArea extends StatelessWidget {
  const WindowDragArea({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!WindowControls.isMacOSDesktop) return child;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanStart: (_) => WindowControls.startDragging(),
      onDoubleTap: () => WindowControls.zoom(),
      child: child,
    );
  }
}
