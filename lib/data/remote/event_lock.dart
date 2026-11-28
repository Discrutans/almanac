/// Короткий эксклюзивный лок события в общем календаре.
const eventLockTtl = Duration(seconds: 90);
const eventLockHeartbeat = Duration(seconds: 45);

class RemoteEventLock {
  const RemoteEventLock({
    required this.eventId,
    required this.deviceId,
    required this.expiresAt,
    this.uid = '',
  });

  final String eventId;
  final String deviceId;
  final String uid;
  final DateTime expiresAt;

  bool isExpired([DateTime? now]) {
    return !(now ?? DateTime.now().toUtc()).toUtc().isBefore(expiresAt.toUtc());
  }

  bool isHeldByOther(String deviceId, [DateTime? now]) {
    if (isExpired(now)) return false;
    return this.deviceId != deviceId;
  }

  factory RemoteEventLock.fromJson(Map<String, dynamic> json) {
    return RemoteEventLock(
      eventId: '${json['event_id'] ?? json['eventId'] ?? ''}',
      deviceId: '${json['device_id'] ?? json['deviceId'] ?? ''}',
      uid: '${json['uid'] ?? json['userId'] ?? ''}',
      expiresAt: parseEventLockExpires(json['expires_at'] ?? json['expiresAt']),
    );
  }

  Map<String, dynamic> toCloudFields() => {
    'eventId': eventId,
    'deviceId': deviceId,
    'uid': uid,
    'expiresAt': expiresAt.toUtc(),
  };
}

DateTime parseEventLockExpires(Object? raw) {
  if (raw is DateTime) return raw.toUtc();
  final parsed = DateTime.tryParse('$raw');
  if (parsed != null) return parsed.toUtc();
  try {
    final dated = (raw as dynamic).toDate();
    if (dated is DateTime) return dated.toUtc();
  } catch (_) {}
  return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
}

/// Можно ли взять лок: нет держателя, истёк TTL, или это то же устройство.
bool canTakeEventLock({
  required String deviceId,
  required DateTime now,
  String? holderDeviceId,
  DateTime? expiresAt,
}) {
  if (holderDeviceId == null || holderDeviceId.isEmpty || expiresAt == null) {
    return true;
  }
  if (!expiresAt.toUtc().isAfter(now.toUtc())) return true;
  return holderDeviceId == deviceId;
}

DateTime eventLockReleasedAt() =>
    DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
