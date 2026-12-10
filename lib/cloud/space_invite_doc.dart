import '../data/profiles/profile_kind.dart';
import 'space_types.dart';

/// Публичная карточка пространства на документе инвайта.
///
/// Гость читает её до вступления. Счётчик [memberCount] включает владельца.
Map<String, dynamic> spaceInviteFields({
  required String spaceId,
  required String ownerId,
  required String name,
  required ProfileKind kind,
  required String inviteCode,
  required List<SpaceJoinField> joinFields,
  required bool bookingOpen,
  required bool rosterOpen,
  required bool membersViewOnly,
  required int memberCount,
}) {
  return {
    'spaceId': spaceId,
    'ownerId': ownerId,
    'name': name,
    'kind': kind.name,
    'inviteCode': inviteCode,
    'joinFields': [for (final field in joinFields) field.toJson()],
    'bookingOpen': bookingOpen,
    'rosterOpen': rosterOpen,
    'membersViewOnly': membersViewOnly,
    'memberCount': memberCount,
  };
}

Map<String, dynamic> spaceInviteFieldsFromRecord(
  SpaceRecord space, {
  required int memberCount,
}) {
  return spaceInviteFields(
    spaceId: space.id,
    ownerId: space.ownerId,
    name: space.name,
    kind: space.kind,
    inviteCode: space.inviteCode,
    joinFields: space.joinFields,
    bookingOpen: space.bookingOpen,
    rosterOpen: space.rosterOpen,
    membersViewOnly: space.membersViewOnly,
    memberCount: memberCount,
  );
}

/// null, если в документе нет полей карточки (старый инвайт только с spaceId).
SpaceRecord? spaceRecordFromInvite(Map<String, dynamic> data) {
  final spaceId = data['spaceId'] as String?;
  final name = data['name'];
  if (spaceId == null || spaceId.isEmpty || name is! String || name.isEmpty) {
    return null;
  }
  final rawFields = data['joinFields'];
  final kind = profileKindFromName(
    data['kind'] as String?,
    fallback: ProfileKind.collaborative,
  );
  return SpaceRecord(
    id: spaceId,
    ownerId: data['ownerId'] as String? ?? '',
    name: name,
    kind: kind == ProfileKind.personal ? ProfileKind.collaborative : kind,
    inviteCode: data['inviteCode'] as String? ?? '',
    joinFields: [
      if (rawFields is List)
        for (final item in rawFields)
          if (item is Map)
            SpaceJoinField.fromJson(Map<String, dynamic>.from(item)),
    ],
    bookingOpen: data['bookingOpen'] == true,
    rosterOpen: data['rosterOpen'] == true,
    membersViewOnly: data['membersViewOnly'] == true,
  );
}

int? inviteMemberCount(Map<String, dynamic>? data) {
  final value = data?['memberCount'];
  if (value is int) return value;
  if (value is num) return value.toInt();
  return null;
}
