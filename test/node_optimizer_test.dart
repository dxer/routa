import 'package:flutter_test/flutter_test.dart';
import 'package:routa/core/routing/node_optimizer.dart';

void main() {
  const regions = {'cur': 'us', 'same1': 'us', 'same2': 'us', 'other1': 'jp'};

  test('keeps the current node when it is already the fastest', () {
    expect(
      chooseOptimizedNode(
        currentTag: 'cur',
        currentRegion: 'us',
        regionByTag: regions,
        measured: {'cur': 100, 'same1': 120, 'other1': 80},
      ),
      isNull,
    );
  });

  test('switches to a same-region candidate within 1.6x of the global best', () {
    expect(
      chooseOptimizedNode(
        currentTag: 'cur',
        currentRegion: 'us',
        regionByTag: regions,
        measured: {'cur': 200, 'same1': 120, 'same2': 150, 'other1': 80},
      ),
      'same1',
    );
  });

  test('leaves the region when the same-region best is too slow', () {
    expect(
      chooseOptimizedNode(
        currentTag: 'cur',
        currentRegion: 'us',
        regionByTag: regions,
        measured: {'cur': 200, 'same1': 200, 'other1': 90},
      ),
      'other1',
    );
  });

  test('switches when the current node timed out', () {
    expect(
      chooseOptimizedNode(
        currentTag: 'cur',
        currentRegion: 'us',
        regionByTag: regions,
        measured: {'same1': 120, 'other1': 80},
      ),
      'same1',
    );
  });

  test('keeps the current node when every candidate timed out', () {
    expect(
      chooseOptimizedNode(
        currentTag: 'cur',
        currentRegion: 'us',
        regionByTag: regions,
        measured: {'cur': 191},
      ),
      isNull,
    );
    expect(
      chooseOptimizedNode(
        currentTag: 'cur',
        currentRegion: 'us',
        regionByTag: regions,
        measured: const {},
      ),
      isNull,
    );
  });

  test('same-region preference never picks something slower than current', () {
    // Current is 100ms; the same-region preference would pick 140ms (<= 144ms
    // global-best bound), but the current node is faster so it stays.
    expect(
      chooseOptimizedNode(
        currentTag: 'cur',
        currentRegion: 'us',
        regionByTag: regions,
        measured: {'cur': 100, 'same1': 140, 'other1': 90},
      ),
      isNull,
    );
  });

  test('only a strict improvement over the current node switches', () {
    expect(
      chooseOptimizedNode(
        currentTag: 'cur',
        currentRegion: 'us',
        regionByTag: regions,
        measured: {'cur': 150, 'same1': 140, 'other1': 90},
      ),
      'same1',
    );
    expect(
      chooseOptimizedNode(
        currentTag: 'cur',
        currentRegion: 'us',
        regionByTag: regions,
        measured: {'cur': 90, 'same1': 140, 'other1': 90},
      ),
      isNull,
    );
  });

  test('falls back to global best when there is no current region', () {
    expect(
      chooseOptimizedNode(
        currentTag: null,
        currentRegion: null,
        regionByTag: regions,
        measured: {'same1': 120, 'other1': 90},
      ),
      'other1',
    );
  });
}
