import 'dart:async';

/// Identifier for a single latency probe target.
///
/// The same node can be tested against different URLs, so both fields are part
/// of the key. Requests for the exact same target can safely share one
/// in-flight probe.
class LatencyTestTarget {
  const LatencyTestTarget({required this.tag, required this.url});

  final String tag;
  final String url;

  @override
  bool operator ==(Object other) =>
      other is LatencyTestTarget && other.tag == tag && other.url == url;

  @override
  int get hashCode => Object.hash(tag, url);
}

/// Coordinates latency probes across manual and batch actions.
///
/// - Concurrent requests for the same `(tag, url)` share one probe.
/// - Calling [cancel] advances the epoch and clears pending entries so stale
///   results from an earlier engine session or deleted node are never applied.
class LatencyTestCoordinator {
  int _epoch = 0;
  final Map<LatencyTestTarget, Future<int?>> _pending = {};

  int get epoch => _epoch;
  int get pendingCount => _pending.length;

  bool isCurrent(int epoch) => epoch == _epoch;

  Future<int?> run({
    required String tag,
    required String url,
    required Future<int?> Function() action,
  }) {
    final target = LatencyTestTarget(tag: tag, url: url);
    final existing = _pending[target];
    if (existing != null) return existing;

    final request = Future<int?>.sync(action);
    _pending[target] = request;
    return request.whenComplete(() {
      if (identical(_pending[target], request)) {
        _pending.remove(target);
      }
    });
  }

  void cancel() {
    _epoch++;
    _pending.clear();
  }
}
