import '../data/profiles/profile_kind.dart';
import '../platform/session_types.dart';

export '../platform/session_types.dart' show SessionFormField;

const kSpaceJoinNameFieldId = 'name';

class SpaceJoinField {
  const SpaceJoinField({
    required this.id,
    required this.label,
    this.required = true,
  });

  final String id;
  final String label;
  final bool required;

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'required': required,
  };

  factory SpaceJoinField.fromJson(Map<String, dynamic> json) {
    return SpaceJoinField(
      id: json['id'] as String,
      label: json['label'] as String,
      required: json['required'] as bool? ?? true,
    );
  }
}

SpaceJoinField spaceJoinNameField({String label = 'Имя'}) {
  return SpaceJoinField(
    id: kSpaceJoinNameFieldId,
    label: label,
    required: true,
  );
}

bool isSpaceJoinNameField(SpaceJoinField field) =>
    field.id == kSpaceJoinNameFieldId;

List<SpaceJoinField> extraSpaceJoinFields(Iterable<SpaceJoinField> fields) {
  return [
    for (final field in fields)
      if (!isSpaceJoinNameField(field)) field,
  ];
}

List<SpaceJoinField> normalizeSpaceJoinFields(
  Iterable<SpaceJoinField> fields, {
  String nameLabel = 'Имя',
}) {
  SpaceJoinField? name;
  final extras = <SpaceJoinField>[];
  final seenExtra = <String>{};
  for (final field in fields) {
    if (isSpaceJoinNameField(field)) {
      final label = field.label.trim().isEmpty ? nameLabel : field.label.trim();
      name ??= spaceJoinNameField(label: label);
      continue;
    }
    final id = field.id.trim();
    if (id.isEmpty || !seenExtra.add(id)) continue;
    final label = field.label.trim();
    if (label.isEmpty) continue;
    extras.add(SpaceJoinField(id: id, label: label, required: field.required));
  }
  return [name ?? spaceJoinNameField(label: nameLabel), ...extras];
}

Map<String, String> ownerMemberFields(String ownerName) {
  return {kSpaceJoinNameFieldId: ownerName.trim()};
}

class SpaceRecord {
  const SpaceRecord({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.kind,
    required this.inviteCode,
    this.joinFields = const [],
    this.quotaExceeded = false,
    this.bookingOpen = false,
    this.rosterOpen = false,
    this.membersViewOnly = false,
  });

  final String id;
  final String ownerId;
  final String name;
  final ProfileKind kind;
  final String inviteCode;
  final List<SpaceJoinField> joinFields;
  final bool quotaExceeded;
  final bool bookingOpen;
  final bool rosterOpen;
  final bool membersViewOnly;

  SpaceRecord copyWith({
    String? name,
    List<SpaceJoinField>? joinFields,
    bool? quotaExceeded,
    bool? bookingOpen,
    bool? rosterOpen,
    bool? membersViewOnly,
  }) {
    return SpaceRecord(
      id: id,
      ownerId: ownerId,
      name: name ?? this.name,
      kind: kind,
      inviteCode: inviteCode,
      joinFields: joinFields ?? this.joinFields,
      quotaExceeded: quotaExceeded ?? this.quotaExceeded,
      bookingOpen: bookingOpen ?? this.bookingOpen,
      rosterOpen: rosterOpen ?? this.rosterOpen,
      membersViewOnly: membersViewOnly ?? this.membersViewOnly,
    );
  }
}

class SpaceMember {
  const SpaceMember({
    required this.id,
    required this.spaceId,
    required this.role,
    required this.fields,
    this.fcmToken,
  });

  final String id;
  final String spaceId;
  final ProfileRole role;
  final Map<String, String> fields;
  final String? fcmToken;

  String get displayName => memberDisplayName(fields);
}

List<MapEntry<String, String>> memberExtraVisibleFields({
  required SpaceMember member,
  required Iterable<SpaceJoinField> schema,
}) {
  return [
    for (final field in extraSpaceJoinFields(schema))
      if ((member.fields[field.id] ?? '').trim().isNotEmpty)
        MapEntry(field.label, member.fields[field.id]!.trim()),
  ];
}

String? spaceAuthorDisplayName({
  required String? uid,
  required Iterable<SpaceMember> members,
}) {
  final me = uid?.trim() ?? '';
  if (me.isEmpty) return null;
  for (final member in members) {
    if (member.id != me) continue;
    final name = memberDisplayName(member.fields, fallback: '');
    return name.isEmpty ? null : name;
  }
  return null;
}

/// Имя из анкеты создателя. Не «Гость».
String memberDisplayName(
  Map<String, String> fields, {
  String fallback = 'Участник',
}) {
  const preferred = ['name', 'client_name', 'displayName', 'имя', 'фио'];
  for (final key in preferred) {
    final direct = fields[key]?.trim();
    if (direct != null && direct.isNotEmpty) return direct;
  }
  for (final entry in fields.entries) {
    final lower = entry.key.toLowerCase();
    if (lower.contains('name') ||
        lower.contains('имя') ||
        lower.contains('фио')) {
      final value = entry.value.trim();
      if (value.isNotEmpty) return value;
    }
  }
  for (final value in fields.values) {
    if (value.trim().isNotEmpty) return value.trim();
  }
  return fallback;
}

/// Ответы анкеты записи — в заметки события и превью.
String bookingRequestNotes(
  Map<String, String> fields, {
  List<SessionFormField> schema = const [],
}) {
  final lines = <String>[];
  if (schema.isNotEmpty) {
    for (final field in schema) {
      final value = fields[field.id]?.trim() ?? '';
      if (value.isEmpty) continue;
      lines.add('${field.label}: $value');
    }
  }
  if (lines.isEmpty) {
    for (final entry in fields.entries) {
      final value = entry.value.trim();
      if (value.isEmpty) continue;
      lines.add('${entry.key}: $value');
    }
  }
  return lines.join('\n');
}

Map<String, dynamic> spaceBookingEventPayload({
  required String title,
  required String requestId,
  required Map<String, String> fields,
  List<SessionFormField> schema = const [],
}) {
  return {
    'title': title,
    'entrySource': 'booking',
    'reminderMinutesBefore': 15,
    'requestId': requestId,
    'notes': bookingRequestNotes(fields, schema: schema),
  };
}

class SpaceEventRecord {
  const SpaceEventRecord({
    required this.id,
    required this.spaceId,
    required this.authorId,
    required this.start,
    required this.end,
    required this.title,
    required this.updatedAt,
    this.payload = const {},
  });

  final String id;
  final String spaceId;
  final String authorId;
  final DateTime start;
  final DateTime end;
  final String title;
  final DateTime updatedAt;
  final Map<String, dynamic> payload;
}

class SpaceService {
  const SpaceService({
    required this.id,
    required this.title,
    required this.durationMinutes,
    this.pauseMinutes = 0,
    this.slotCapacity = 1,
    this.cycleStartDate,
    this.workDays = 0,
    this.restDays = 0,
    this.slotStarts = const [],
    this.formFields = const [],
  });

  final String id;
  final String title;
  final int durationMinutes;
  final int pauseMinutes;
  final int slotCapacity;
  final DateTime? cycleStartDate;
  final int workDays;
  final int restDays;
  final List<int> slotStarts;
  final List<SessionFormField> formFields;

  bool get hasCycle => cycleStartDate != null && workDays > 0 && restDays > 0;

  bool get usesSlotStarts => slotStarts.isNotEmpty;
}

class SpaceWorkWindow {
  const SpaceWorkWindow({
    required this.id,
    required this.startMinutes,
    required this.endMinutes,
    this.weekday = 0,
    this.day,
  });

  final String id;

  /// 1 = Monday … 7 = Sunday. 0, если окно привязано к [day].
  final int weekday;
  final DateTime? day;
  final int startMinutes;
  final int endMinutes;

  bool get isDated => day != null;
}

enum SpaceRequestStatus { pending, confirmed, rejected }

String spaceSlotLockId({required DateTime start, required String serviceId}) =>
    '${start.toUtc().millisecondsSinceEpoch}_$serviceId';

class SpaceBookingRequest {
  const SpaceBookingRequest({
    required this.id,
    required this.spaceId,
    required this.serviceId,
    required this.start,
    required this.end,
    required this.memberId,
    required this.fields,
    required this.status,
  });

  final String id;
  final String spaceId;
  final String serviceId;
  final DateTime start;
  final DateTime end;
  final String memberId;
  final Map<String, String> fields;
  final SpaceRequestStatus status;
}

class SpacePush {
  const SpacePush({
    required this.spaceId,
    required this.title,
    required this.body,
    this.eventId,
  });

  final String spaceId;
  final String title;
  final String body;
  final String? eventId;
}
