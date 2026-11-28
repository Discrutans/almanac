import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cloud/cloud_features.dart';

import '../cloud/firebase_bootstrap.dart';
import '../core/localization/app_localizations.dart';
import '../core/theme/almanac_tokens.dart';
import '../core/ui/almanac_card.dart';
import '../core/ui/almanac_feedback.dart';
import '../data/profiles/profile_kind.dart';
import '../state/app_providers.dart';

class OwnerCloudCard extends ConsumerWidget {
  const OwnerCloudCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final entitlement = ref.watch(almanacEntitlementProvider);
    final controller = ref.watch(entitlementControllerProvider);
    final muted = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: context.almanacColors.muted);
    return AlmanacCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.cloudOwnerPayTitle,
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AlmanacSpacing.xs),
          Text(l10n.cloudOwnerPayHint, style: muted),
          const SizedBox(height: AlmanacSpacing.sm),
          if (entitlement.isOwnerSubscribed)
            Text(l10n.cloudSubscribeActive, style: muted)
          else if (!entitlement.storeAvailable)
            Text(l10n.cloudSubscribeUnavailable, style: muted)
          else
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => unawaited(_buy(context, ref)),
                child: Text(l10n.cloudSubscribeAction),
              ),
            ),
          if (kDebugMode)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.cloudDebugUnlock),
              value: controller.debugUnlocked,
              onChanged: (value) => unawaited(_debugToggle(ref, value)),
            ),
        ],
      ),
    );
  }
}

Future<void> _buy(BuildContext context, WidgetRef ref) async {
  final ok = await ref.read(entitlementControllerProvider).buy();
  if (!context.mounted) return;
  if (!ok) {
    AlmanacFeedback.showError(
      context,
      AppLocalizations.of(context).cloudSubscribeUnavailable,
    );
    return;
  }
  await syncOwnedSpaceFlags(ref);
}

Future<void> _debugToggle(WidgetRef ref, bool value) async {
  await ref.read(entitlementControllerProvider).setDebugUnlocked(value);
  await syncOwnedSpaceFlags(ref);
}

Future<void> syncOwnedSpaceFlags(
  WidgetRef ref, {
  TargetPlatform? platform,
}) async {
  if (!isRemoteSpaceCloudReady()) return;
  final subscribed = ref.read(almanacEntitlementProvider).isOwnerSubscribed;
  final writeRoster = shouldWriteOwnedSpaceFlags(
    subscribed: subscribed,
    platform: platform ?? defaultTargetPlatform,
  );
  final cloud = ref.read(spaceCloudProvider);
  for (final profile in ref.read(contextProfilesProvider).profiles) {
    if (profile.kind == ProfileKind.personal) continue;
    if (profile.role != ProfileRole.owner) continue;
    try {
      await cloud.setSpaceFlags(
        profile.id,
        bookingOpen: profile.kind == ProfileKind.booking ? true : null,
        rosterOpen: writeRoster ? subscribed : null,
      );
    } catch (_) {}
  }
}
