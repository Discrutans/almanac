import '../platform/group_plan_types.dart';

Map<String, dynamic> planInviteFields(GroupPlan plan) => {
  'spaceId': plan.profileId,
  'planId': plan.id,
  ...groupPlanToSpaceFields(plan),
};

Map<String, dynamic> groupPlanToSpaceFields(GroupPlan plan) => {
  'profileId': plan.profileId,
  'token': plan.token,
  'title': plan.title,
  'slots': [for (final slot in plan.slots) slot.toJson()],
  'status': plan.status.name,
  'selectedSlotId': plan.selectedSlotId,
  'notes': plan.notes,
};

GroupPlan groupPlanFromSpaceFields({
  required String id,
  required String spaceId,
  required Map<String, dynamic> data,
  List<PlanVote> votes = const [],
}) {
  final rawSlots = data['slots'];
  return GroupPlan(
    id: id,
    profileId: data['profileId'] as String? ?? spaceId,
    token: data['token'] as String? ?? '',
    title: data['title'] as String? ?? '',
    slots: [
      if (rawSlots is List)
        for (final item in rawSlots)
          if (item is Map) PlanSlot.fromJson(Map<String, dynamic>.from(item)),
    ],
    votes: votes,
    status: GroupPlanStatus.values.firstWhere(
      (value) => value.name == data['status'],
      orElse: () => GroupPlanStatus.open,
    ),
    selectedSlotId: data['selectedSlotId'] as String?,
    notes: data['notes'] as String?,
  );
}

PlanVote planVoteFromFields(String id, Map<String, dynamic> data) {
  final rawSlots = data['slotIds'];
  return PlanVote(
    id: id,
    participantName: data['participantName'] as String? ?? '',
    slotIds: [
      if (rawSlots is List)
        for (final item in rawSlots) item.toString(),
    ],
    createdAt:
        DateTime.tryParse('${data['createdAt']}') ?? DateTime.now().toUtc(),
  );
}
