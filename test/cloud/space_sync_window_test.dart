import 'package:almanac/cloud/space_sync_window.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('spaceSyncWindow is current month plus or minus two', () {
    final window = spaceSyncWindow(DateTime(2026, 11, 17));
    expect(window.start, DateTime(2026, 9, 1));
    expect(window.end, DateTime(2027, 2, 1));
  });

  test('old events fall outside the sync window', () {
    final window = spaceSyncWindow(DateTime(2026, 11, 17));
    expect(
      eventOverlapsSyncWindow(
        start: DateTime(2026, 1, 1, 10),
        end: DateTime(2026, 1, 1, 11),
        window: window,
      ),
      isFalse,
    );
    expect(
      eventOverlapsSyncWindow(
        start: DateTime(2026, 11, 17, 18),
        end: DateTime(2026, 11, 17, 19),
        window: window,
      ),
      isTrue,
    );
  });
}
