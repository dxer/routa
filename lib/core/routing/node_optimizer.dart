/// Pure selection rule behind the home "Optimize" action.
///
/// [measured] contains responsive node tags mapped to their HTTP latency in
/// milliseconds (timeouts are omitted). The current node may be included; it
/// is kept unless another candidate is strictly faster. Same-region
/// alternatives win when their best latency is within 1.6x of the global best,
/// so the exit stays geographically close when that is nearly as fast.
///
/// Returns the tag to switch to, or `null` to keep the current node.
String? chooseOptimizedNode({
  required String? currentTag,
  required String? currentRegion,
  required Map<String, String> regionByTag,
  required Map<String, int> measured,
}) {
  if (measured.isEmpty) return null;
  final currentLatency = currentTag == null ? null : measured[currentTag];
  final others = measured.entries
      .where((e) => e.key != currentTag)
      .toList()
    ..sort((a, b) => a.value.compareTo(b.value));
  if (others.isEmpty) return null;

  final allBest = measured.entries.toList()
    ..sort((a, b) => a.value.compareTo(b.value));
  final sameRegion = others
      .where(
        (e) => currentRegion != null && regionByTag[e.key] == currentRegion,
      )
      .toList();
  final MapEntry<String, int> best;
  if (sameRegion.isNotEmpty &&
      sameRegion.first.value <= allBest.first.value * 1.6) {
    best = sameRegion.first;
  } else {
    best = allBest.first;
  }
  if (best.key == currentTag) return null;
  if (currentLatency != null && currentLatency <= best.value) return null;
  return best.key;
}
