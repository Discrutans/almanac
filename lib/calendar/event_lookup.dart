import '../data/events/event_repository.dart';
import 'calendar_types.dart';

/// Ищет событие во всех профилях устройства, затем в уже загруженной сетке.
AppEvent? findEventAcrossProfiles({
  required EventRepository repository,
  required Iterable<String> profileIds,
  required String eventId,
  Iterable<AppEvent> visibleEvents = const [],
}) {
  for (final profileId in profileIds) {
    for (final event in repository.getMasterEvents(profileId: profileId)) {
      if (event.id == eventId) {
        return event.copyWith(contextProfileId: profileId);
      }
    }
  }
  for (final event in visibleEvents) {
    if (event.id == eventId) return event;
  }
  return null;
}
