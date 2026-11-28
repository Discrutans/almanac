import 'package:almanac/calendar/widgets/chrome/date_cell.dart';
import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:almanac/core/theme/almanac_tokens.dart';
import 'package:almanac/data/holidays/russian_holidays.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('weekday holiday number uses day-off color and star', (
    tester,
  ) async {
    final date = DateTime(2026, 2, 23);
    final holiday = RussianHolidays.onDate(date);
    expect(holiday, isNotNull);
    expect(date.weekday, DateTime.monday);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAlmanacTheme(
          seedColor: AlmanacBrand.accentEnd,
          brightness: Brightness.dark,
        ),
        home: Scaffold(
          body: SizedBox(
            width: 56,
            height: 56,
            child: DateCell(
              date: date,
              holiday: holiday,
              onTap: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final text = tester.widget<Text>(find.text('23'));
    final scheme = Theme.of(tester.element(find.text('23'))).colorScheme;
    expect(text.style?.color, AlmanacColors.of(scheme).weekend);
    final star = tester.widget<HolidayStarMark>(
      find.byKey(ValueKey('holiday-star-${date.year}-${date.month}-${date.day}')),
    );
    expect(star.size, DateCell.holidayStarSize);
    expect(star.size, greaterThanOrEqualTo(16));
    expect(find.byIcon(Icons.star_rounded), findsNothing);
  });

  test('holiday star path fills most of the mark', () {
    final path = holidayStarPath(const Size.square(16));
    final bounds = path.getBounds();
    expect(bounds.width, greaterThan(12));
    expect(bounds.height, greaterThan(14));
    expect(path.contains(const Offset(8, 1)), isTrue);
  });
}
