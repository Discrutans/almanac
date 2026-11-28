import 'package:almanac/core/localization/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final ru = AppLocalizations.forLocale(const Locale('ru'));
  final en = AppLocalizations.forLocale(const Locale('en'));

  test('weekRange keeps month name inside a month', () {
    expect(
      ru.weekRange(DateTime(2026, 6, 15), DateTime(2026, 6, 21)),
      '15-21 Июнь 2026',
    );
    expect(
      ru.weekRange(DateTime(2026, 6, 17), DateTime(2026, 6, 19)),
      '17-19 Июнь 2026',
    );
    expect(
      en.weekRange(DateTime(2026, 6, 15), DateTime(2026, 6, 21)),
      '15-21 June 2026',
    );
  });

  test('weekRange uses compact numbers only across months', () {
    expect(
      ru.weekRange(DateTime(2026, 11, 26), DateTime(2026, 12, 2)),
      '26.11-02.12.2026',
    );
    expect(
      ru.weekRange(DateTime(2026, 12, 26), DateTime(2027, 1, 2)),
      '26.12.2026-02.01.2027',
    );
    expect(
      en.weekRange(DateTime(2026, 11, 26), DateTime(2026, 12, 2)),
      '26.11-02.12.2026',
    );
  });

  test('month titles keep names, not numeric ranges', () {
    expect(ru.monthYear(11, 2026), 'Ноябрь 2026');
    expect(en.monthYear(11, 2026), 'November 2026');
  });
}
