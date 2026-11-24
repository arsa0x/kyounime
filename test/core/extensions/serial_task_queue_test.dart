import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/core/extensions/serial_task_queue.dart';

void main() {
  group('SerialTaskQueue', () {
    test('executes tasks in FIFO order', () async {
      final queue = SerialTaskQueue();
      final firstTaskGate = Completer<void>();
      final events = <String>[];

      final first = queue.run(() async {
        events.add('first:start');
        await firstTaskGate.future;
        events.add('first:end');
        return 1;
      });

      final second = queue.run(() async {
        events.add('second');
        return 2;
      });

      await pumpEventQueue();
      expect(events, ['first:start']);

      firstTaskGate.complete();

      expect(await first, 1);
      expect(await second, 2);
      expect(events, ['first:start', 'first:end', 'second']);
    });

    test('continues processing after a task fails', () async {
      final queue = SerialTaskQueue();

      final failed = queue.run<int>(
        () async => throw StateError('task failed'),
      );
      final next = queue.run(() async => 42);

      await expectLater(failed, throwsA(isA<StateError>()));
      expect(await next, 42);
    });
  });
}
