import 'package:almanac/calendar/calendar_types.dart';
import 'package:almanac/calendar/event_lookup.dart';
import 'package:almanac/data/events/event_repository.dart';
import 'package:almanac/notifications/event_reminder_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reminder payload opens the matching personal event', () {
    final repo = InMemoryEventRepository(seedDemoData: false);
    const profileId = 'personal';
    repo.ensureProfile(profileId);
    final start = DateTime(2026, 11, 17, 9);
    final event = AppEvent(
      id: 'dentist',
      dateTimeRange: DateTimeRange(
        start: start,
        end: start.add(const Duration(hours: 1)),
      ),
      title: 'стоматолог',
      startTime: '09:00',
      endTime: '10:00',
      color: Colors.teal,
      reminderMinutesBefore: 15,
      contextProfileId: profileId,
    );
    repo.addEvent(profileId: profileId, event: event);

    EventReminderService.pendingEventId.value = 'dentist';
    final pendingId = EventReminderService.pendingEventId.value;
    EventReminderService.pendingEventId.value = null;

    final found = findEventAcrossProfiles(
      repository: repo,
      profileIds: const [profileId],
      eventId: pendingId!,
    );
    expect(found, isNotNull);
    expect(found!.id, 'dentist');
    expect(found.title, 'стоматолог');
    expect(found.contextProfileId, profileId);
    expect(EventReminderService.pendingEventId.value, isNull);
  });

  test('lookup searches every profile, not only the active one', () {
    final repo = InMemoryEventRepository(seedDemoData: false);
    repo.ensureProfile('mine');
    repo.ensureProfile('family');
    final start = DateTime(2026, 11, 17, 18);
    repo.addEvent(
      profileId: 'family',
      event: AppEvent(
        id: 'school',
        dateTimeRange: DateTimeRange(
          start: start,
          end: start.add(const Duration(hours: 1)),
        ),
        title: 'школа 18:00',
        startTime: '18:00',
        endTime: '19:00',
        color: Colors.orange,
      ),
    );

    final found = findEventAcrossProfiles(
      repository: repo,
      profileIds: const ['mine', 'family'],
      eventId: 'school',
    );
    expect(found?.title, 'школа 18:00');
    expect(found?.contextProfileId, 'family');
  });
}
