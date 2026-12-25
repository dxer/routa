import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:routa/core/engine/latency_test_coordinator.dart';

void main() {
  test('deduplicates concurrent probes for the same target and URL', () async {
    final coordinator = LatencyTestCoordinator();
    final gate = Completer<int?>();
    var calls = 0;

    Future<int?> probe() {
      calls++;
      return gate.future;
    }

    final first = coordinator.run(tag: 'HK', url: 'https://a', action: probe);
    final second = coordinator.run(tag: 'HK', url: 'https://a', action: probe);
    expect(calls, 1);
    expect(coordinator.pendingCount, 1);

    gate.complete(120);
    expect(await first, 120);
    expect(await second, 120);
    expect(coordinator.pendingCount, 0);
  });

  test('keeps different probe URLs independent', () async {
    final coordinator = LatencyTestCoordinator();
    var calls = 0;

    final a = coordinator.run(tag: 'HK', url: 'https://a', action: () async {
      calls++;
      return 100;
    });
    final b = coordinator.run(tag: 'HK', url: 'https://b', action: () async {
      calls++;
      return 200;
    });

    expect(await a, 100);
    expect(await b, 200);
    expect(calls, 2);
    expect(coordinator.pendingCount, 0);
  });

  test('cancel clears pending work and makes the old epoch stale', () async {
    final coordinator = LatencyTestCoordinator();
    final oldGate = Completer<int?>();
    final oldEpoch = coordinator.epoch;
    var calls = 0;

    final oldRun = coordinator.run(
      tag: 'HK',
      url: 'https://a',
      action: () {
        calls++;
        return oldGate.future;
      },
    );
    expect(coordinator.isCurrent(oldEpoch), isTrue);
    coordinator.cancel();
    expect(coordinator.isCurrent(oldEpoch), isFalse);
    expect(coordinator.pendingCount, 0);

    final newRun = coordinator.run(
      tag: 'HK',
      url: 'https://a',
      action: () async {
        calls++;
        return 42;
      },
    );
    expect(calls, 2);
    expect(await newRun, 42);

    oldGate.complete(999);
    expect(await oldRun, 999);
    // A stale completion must not remove the newer request entry.
    expect(coordinator.pendingCount, 0);
  });

  test('failed probe releases the pending entry', () async {
    final coordinator = LatencyTestCoordinator();

    await expectLater(
      coordinator.run(
        tag: 'HK',
        url: 'https://a',
        action: () async => throw StateError('boom'),
      ),
      throwsStateError,
    );
    expect(coordinator.pendingCount, 0);

    final recovered = await coordinator.run(
      tag: 'HK',
      url: 'https://a',
      action: () async => 64,
    );
    expect(recovered, 64);
  });
}
