import 'package:almanac/calendar/calendar_types.dart';
import 'package:almanac/calendar/event_display_info.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('compactPreviewText skips bracket headers', () {
    const raw =
        '[Заметка · день 251 · 360 симв.]\nНужно купить хлеб и молоко для ужина';
    expect(compactPreviewText(raw), 'Нужно купить хлеб и молоко для ужина');
  });

  test('compactPreviewText trims long text on a word boundary', () {
    final preview = compactPreviewText(
      'alpha beta gamma delta epsilon',
      maxChars: 18,
    );
    expect(preview, 'alpha beta gamma…');
  });

  test('compactEventTitle strips character-count suffix', () {
    expect(compactEventTitle('Событие · 9.9 · 360 симв.'), 'Событие · 9.9');
  });

  test('compactEventTitle keeps ordinary titles', () {
    expect(compactEventTitle('Встреча с заказчиком'), 'Встреча с заказчиком');
  });

  test('eventNotesForDisplay hides a space id stored as notes', () {
    final event = AppEvent(
      id: AppEvent.bookingSlotEventId('5NTjdwSZS3AgzyrsJ13u', 'cut-1'),
      dateTimeRange: DateTimeRange(
        start: DateTime(2026, 12, 1, 10),
        end: DateTime(2026, 12, 1, 11, 30),
      ),
      title: 'Игры',
      startTime: '10:00',
      endTime: '11:30',
      color: Colors.pink,
      notes: '5NTjdwSZS3AgzyrsJ13u',
      contextProfileId: '5NTjdwSZS3AgzyrsJ13u',
    ).taggedWith(CalendarEntrySource.bookingSlot);
    expect(eventNotesForDisplay(event), isNull);
  });

  test('eventNotesForDisplay keeps ordinary notes', () {
    final event = AppEvent(
      id: 'e1',
      dateTimeRange: DateTimeRange(
        start: DateTime(2026, 12, 1, 10),
        end: DateTime(2026, 12, 1, 11),
      ),
      title: 'Игры',
      startTime: '10:00',
      endTime: '11:00',
      color: Colors.pink,
      notes: 'Взять мячи',
      contextProfileId: 'home',
    );
    expect(eventNotesForDisplay(event), 'Взять мячи');
  });
}
