import '../data/profiles/context_profile.dart';
import '../data/profiles/profile_kind.dart';
import 'space_types.dart';

/// Токен на телефоне: владелец с Play **или** пространство, где `rosterOpen`.
bool shouldRegisterSpacePush({
  required bool localSubscribed,
  required Iterable<String> spaceIds,
}) {
  return localSubscribed || spaceIds.isNotEmpty;
}

/// Куда писать токен. Не слабеет `CloudFeature.usePush` для extraSpace.
List<String> spaceIdsForPushToken({
  required bool localSubscribed,
  required Iterable<ContextProfile> profiles,
  required Map<String, SpaceRecord> spacesById,
}) {
  return [
    for (final profile in profiles)
      if (profile.kind != ProfileKind.personal)
        if (spacesById[profile.id]?.rosterOpen == true ||
            (localSubscribed && profile.role == ProfileRole.owner))
          profile.id,
  ];
}

/// Зеркало `functions/index.js` `onSpaceEventWrite`.
bool shouldSendSpaceEventPush({
  required bool isCreate,
  required bool isUndated,
  required String authorId,
  required String recipientId,
}) {
  if (!isCreate) return false;
  if (isUndated) return false;
  if (authorId.isNotEmpty && authorId == recipientId) return false;
  return true;
}
