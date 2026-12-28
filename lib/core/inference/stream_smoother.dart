import 'dart:async';

/// Smooths bursty token streams so words appear progressively and naturally
/// without adding noticeable perceived latency.
///
/// Adapts emit chunk size automatically based on buffered backlog so short
/// answers feel silky smooth and fast generations never lag behind.
Stream<String> smoothTextStream(
  Stream<String> source, {
  bool enabled = true,
  Duration tickInterval = const Duration(milliseconds: 18),
}) {
  if (!enabled) return source;

  final controller = StreamController<String>();
  final buffer = StringBuffer();
  var sourceDone = false;
  StreamSubscription<String>? sub;
  Timer? timer;

  void flushAll() {
    if (buffer.isNotEmpty && !controller.isClosed) {
      controller.add(buffer.toString());
      buffer.clear();
    }
  }

  void tick() {
    if (controller.isClosed) {
      timer?.cancel();
      return;
    }
    final remaining = buffer.toString();
    if (remaining.isEmpty) {
      if (sourceDone) {
        timer?.cancel();
        controller.close();
      }
      return;
    }

    // Adaptive pacing: emit tiny slices when buffer is small, speed up when falling behind.
    final int emitCount;
    if (sourceDone && remaining.length > 64) {
      emitCount = (remaining.length / 4).ceil();
    } else if (remaining.length > 48) {
      emitCount = 12;
    } else if (remaining.length > 24) {
      emitCount = 6;
    } else if (remaining.length > 10) {
      emitCount = 3;
    } else {
      emitCount = 2;
    }

    final safeCount = emitCount.clamp(1, remaining.length);
    controller.add(remaining.substring(0, safeCount));
    buffer
      ..clear()
      ..write(remaining.substring(safeCount));
  }

  controller.onListen = () {
    sub = source.listen(
      (chunk) {
        if (chunk.isEmpty) return;
        buffer.write(chunk);
      },
      onError: (Object err, StackTrace st) {
        flushAll();
        if (!controller.isClosed) controller.addError(err, st);
      },
      onDone: () {
        sourceDone = true;
      },
      cancelOnError: false,
    );
    timer = Timer.periodic(tickInterval, (_) => tick());
  };

  controller.onCancel = () async {
    timer?.cancel();
    await sub?.cancel();
  };

  return controller.stream;
}
