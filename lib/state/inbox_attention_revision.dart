import 'package:flutter_riverpod/flutter_riverpod.dart';

final inboxAttentionRevisionProvider = StateProvider<int>((ref) => 0);

void bumpInboxAttention(WidgetRef ref) {
  ref.read(inboxAttentionRevisionProvider.notifier).state++;
}
