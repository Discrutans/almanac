class AlmanacEntitlement {
  const AlmanacEntitlement({
    required this.isOwnerSubscribed,
    required this.storeAvailable,
  });

  static const none = AlmanacEntitlement(
    isOwnerSubscribed: false,
    storeAvailable: false,
  );

  final bool isOwnerSubscribed;
  final bool storeAvailable;

  bool get canAddMember => isOwnerSubscribed;
  bool get canUsePush => isOwnerSubscribed;
}
