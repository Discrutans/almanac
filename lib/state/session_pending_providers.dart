import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../platform/session_types.dart';

/// Pending booking request from a remote session (self-hosted server).
class RemoteSessionPendingRequest {
  const RemoteSessionPendingRequest({
    required this.sessionToken,
    required this.sessionTitle,
    required this.request,
    required this.formFields,
    required this.slots,
  });

  final String sessionToken;
  final String sessionTitle;
  final SessionBookingRequest request;
  final List<SessionFormField> formFields;
  final List<SessionSlot> slots;
}

final remoteSessionPendingErrorProvider = StateProvider<String?>((ref) => null);

/// Pending-заявки с удалённого session API больше не загружаются.
final remoteSessionPendingProvider =
    FutureProvider<List<RemoteSessionPendingRequest>>((ref) async {
      return const [];
    });

/// Список pending-заявок с сервера (без AsyncValue в UI).
final remoteSessionPendingListProvider =
    Provider<List<RemoteSessionPendingRequest>>((ref) {
      return ref.watch(remoteSessionPendingProvider).valueOrNull ?? const [];
    });

void refreshRemoteSessionPending(WidgetRef ref) {
  ref.invalidate(remoteSessionPendingProvider);
  ref.invalidate(openBookingSessionsProvider);
}

/// Открытые сессии записи активного профиля (график слотов для участников).
final openBookingSessionsProvider = FutureProvider<List<PlatformSession>>((
  ref,
) async {
  return const [];
});

Future<bool> decideRemoteSessionPending(
  WidgetRef ref, {
  required RemoteSessionPendingRequest item,
  required SessionBookingRequestStatus status,
}) async {
  return false;
}
