import 'package:almanac/calendar/calendar_types.dart';
import 'package:almanac/calendar/note_attachment.dart';
import 'package:almanac/cloud/space_author.dart';
import 'package:almanac/cloud/space_event_codec.dart';
import 'package:almanac/cloud/space_types.dart';
import 'package:almanac/data/profiles/profile_kind.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

AppEvent _event({
  required String id,
  bool isUndated = false,
  String? authorId,
  String? authorDisplayName,
}) {
  return AppEvent(
    id: id,
    dateTimeRange: DateTimeRange(
      start: DateTime(2026, 11, 22, 10),
      end: DateTime(2026, 11, 22, 11),
    ),
    title: 'Dinner',
    startTime: '10:00',
    endTime: '11:00',
    color: const Color(0xFF336699),
    isUndated: isUndated,
    authorId: authorId,
    authorDisplayName: authorDisplayName,
  );
}

void main() {
  test('space codec round-trips isUndated, authorId and name', () {
    final encoded = spaceEventFromApp(
      event: _event(
        id: 'e1',
        isUndated: true,
        authorId: 'u-mom',
        authorDisplayName: 'Мама',
      ),
      spaceId: 'space-home',
      authorId: 'u-mom',
    );
    final decoded = appEventFromSpace(encoded);
    expect(decoded.isUndated, isTrue);
    expect(decoded.authorId, 'u-mom');
    expect(decoded.authorDisplayName, 'Мама');
  });

  test('missing isUndated in payload is dated', () {
    final record = SpaceEventRecord(
      id: 'legacy',
      spaceId: 'space-home',
      authorId: 'u-dad',
      start: DateTime(2026, 11, 22, 10),
      end: DateTime(2026, 11, 22, 11),
      title: 'Walk',
      updatedAt: DateTime.utc(2026, 11, 22),
      payload: const {'title': 'Walk'},
    );
    expect(appEventFromSpace(record).isUndated, isFalse);
  });

  test('stamp uses member name not space title', () {
    const owner = SpaceMember(
      id: 'u-owner',
      spaceId: 'home',
      role: ProfileRole.owner,
      fields: {'name': 'Мария'},
    );
    final stamped = stampSpaceAuthor(
      event: _event(id: 'e1'),
      uid: 'u-owner',
      members: const [owner],
    );
    expect(stamped.authorId, 'u-owner');
    expect(stamped.authorDisplayName, 'Мария');
  });

  test('space codec round-trips nested checklist body', () {
    const items = [
      ChecklistItem(
        id: 'buy',
        title: 'Купить',
        children: [
          ChecklistItem(
            id: 'milk',
            title: 'Молоко',
            completed: true,
            quantity: 2,
          ),
        ],
      ),
      ChecklistItem(id: 'call', title: 'Позвонить'),
    ];
    final encoded = spaceEventFromApp(
      event: AppEvent(
        id: 'list-1',
        dateTimeRange: DateTimeRange(
          start: DateTime(2026, 11, 22, 10),
          end: DateTime(2026, 11, 22, 11),
        ),
        title: 'Дела',
        startTime: '10:00',
        endTime: '11:00',
        color: const Color(0xFF336699),
        kind: CalendarEntryKind.checklist,
        checklist: items,
      ),
      spaceId: 'space-home',
      authorId: 'u-mom',
    );
    expect(encoded.payload['checklistJson'], isA<String>());
    final decoded = appEventFromSpace(encoded);
    expect(decoded.kind, CalendarEntryKind.checklist);
    expect(decoded.checklist, hasLength(2));
    expect(decoded.checklist.first.id, 'buy');
    expect(decoded.checklist.first.title, 'Купить');
    expect(decoded.checklist.first.children.single.title, 'Молоко');
    expect(decoded.checklist.first.children.single.completed, isTrue);
    expect(decoded.checklist.first.children.single.quantity, 2);
    expect(decoded.checklist.last.title, 'Позвонить');
  });

  test('space codec round-trips pomodoro config and timer', () {
    final encoded = spaceEventFromApp(
      event: AppEvent(
        id: 'focus-1',
        dateTimeRange: DateTimeRange(
          start: DateTime(2026, 11, 22, 10),
          end: DateTime(2026, 11, 22, 11),
        ),
        title: 'Фокус',
        startTime: '10:00',
        endTime: '11:00',
        color: const Color(0xFF336699),
        pomodoroEnabled: true,
        pomodoroWorkMinutes: 50,
        pomodoroBreakMinutes: 10,
        pomodoroCompletedSessions: 2,
        pomodoroRemainingSeconds: 1200,
        pomodoroOnBreak: false,
      ),
      spaceId: 'space-home',
      authorId: 'u-mom',
    );
    expect(encoded.payload['pomodoroEnabled'], isTrue);
    expect(encoded.payload['pomodoroWorkMinutes'], 50);
    expect(encoded.payload['pomodoroBreakMinutes'], 10);
    expect(encoded.payload['pomodoroRemainingSeconds'], 1200);
    final decoded = appEventFromSpace(encoded);
    expect(decoded.pomodoroEnabled, isTrue);
    expect(decoded.pomodoroWorkMinutes, 50);
    expect(decoded.pomodoroBreakMinutes, 10);
    expect(decoded.pomodoroCompletedSessions, 2);
    expect(decoded.pomodoroRemainingSeconds, 1200);
    expect(decoded.isPomodoroOnBreak, isFalse);
  });

  test('space codec round-trips kanban board column and order', () {
    final encoded = spaceEventFromApp(
      event: AppEvent(
        id: 'card-1',
        dateTimeRange: DateTimeRange(
          start: DateTime(2026, 11, 22, 10),
          end: DateTime(2026, 11, 22, 11),
        ),
        title: 'Карточка',
        startTime: '10:00',
        endTime: '11:00',
        color: const Color(0xFF336699),
        boardStatus: EventBoardStatus.doing,
        boardSortIndex: 2,
      ),
      spaceId: 'space-home',
      authorId: 'u-mom',
    );
    expect(encoded.payload['boardStatus'], 'doing');
    expect(encoded.payload['boardSortIndex'], 2);
    final decoded = appEventFromSpace(encoded);
    expect(decoded.boardStatus, EventBoardStatus.doing);
    expect(decoded.boardSortIndex, 2);
  });

  test('space codec round-trips recurrence, finance and attachments', () {
    final encoded = spaceEventFromApp(
      event: AppEvent(
        id: 'full-1',
        dateTimeRange: DateTimeRange(
          start: DateTime(2026, 11, 22, 10),
          end: DateTime(2026, 11, 22, 11),
        ),
        title: 'Серия',
        startTime: '10:00',
        endTime: '11:00',
        color: const Color(0xFF336699),
        rrule: 'FREQ=WEEKLY;BYDAY=MO',
        recurrenceUntil: DateTime(2027, 1, 1),
        seriesId: 'full-1',
        parentEventId: 'parent-1',
        recurrenceExclusions: [DateTime(2026, 11, 30)],
        incomeAmount: 4500,
        isGift: true,
        overtimeMinutes: 20,
        shiftSkipped: true,
        unpaidMinutes: 15,
        attachments: const [
          NoteAttachment(
            id: 'a1',
            fileName: 'scan.pdf',
            storagePath: 'note-1/a1.pdf',
            mimeType: 'application/pdf',
          ),
        ],
      ),
      spaceId: 'space-home',
      authorId: 'u-mom',
    );
    expect(encoded.payload['rrule'], contains('FREQ=WEEKLY;BYDAY=MO'));
    expect(encoded.payload['incomeAmount'], 4500);
    expect(encoded.payload['isGift'], isTrue);
    expect(encoded.payload['attachmentsJson'], isA<String>());
    final decoded = appEventFromSpace(encoded);
    expect(decoded.rrule, 'FREQ=WEEKLY;BYDAY=MO');
    expect(decoded.recurrenceUntil, DateTime(2027, 1, 1));
    expect(decoded.seriesId, 'full-1');
    expect(decoded.parentEventId, 'parent-1');
    expect(decoded.recurrenceExclusions, [DateTime(2026, 11, 30)]);
    expect(decoded.incomeAmount, 4500);
    expect(decoded.isGift, isTrue);
    expect(decoded.overtimeMinutes, 20);
    expect(decoded.shiftSkipped, isTrue);
    expect(decoded.unpaidMinutes, 15);
    expect(decoded.attachments, hasLength(1));
    expect(decoded.attachments.single.fileName, 'scan.pdf');
  });

  test('empty authorId does not fall back to a name', () {
    final record = SpaceEventRecord(
      id: 'anon',
      spaceId: 'space-home',
      authorId: '',
      start: DateTime(2026, 11, 22, 10),
      end: DateTime(2026, 11, 22, 11),
      title: 'Note',
      updatedAt: DateTime.utc(2026, 11, 22),
      payload: const {'title': 'Note'},
    );
    expect(appEventFromSpace(record).authorId, isNull);
  });

  test('codec always writes extraIntervals notes reminder and pomodoro', () {
    final encoded = spaceEventFromApp(
      event: _event(id: 'sparse'),
      spaceId: 'space-home',
      authorId: 'u-mom',
    );
    expect(encoded.payload.containsKey('extraIntervals'), isTrue);
    expect(encoded.payload['extraIntervals'], isEmpty);
    expect(encoded.payload.containsKey('notes'), isTrue);
    expect(encoded.payload.containsKey('reminderMinutesBefore'), isTrue);
    expect(encoded.payload['pomodoroEnabled'], isFalse);
  });
}
