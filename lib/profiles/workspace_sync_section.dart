import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cloud/firebase_bootstrap.dart';
import '../cloud/firebase_project_config.dart';
import '../core/localization/app_localizations.dart';
import '../core/theme/almanac_tokens.dart';
import '../core/ui/almanac_card.dart';
import '../core/ui/almanac_feedback.dart';
import '../state/app_providers.dart';
import '../state/space_providers.dart';
import 'shared_place_guide.dart';

/// Оглавление гида «общее место». На личном: войти по ссылке, без оплаты.
/// Уведомления живут в Календарь, не здесь.
class WorkspaceSyncSection extends ConsumerWidget {
  const WorkspaceSyncSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    ref.watch(platformSettingsRevisionProvider);
    ref.watch(firebaseCloudRevisionProvider);
    final quotaFull = ref.watch(spaceQuotaNoticeProvider);
    final ready = isRemoteSpaceCloudReady();

    late final String body;
    if (quotaFull) {
      body = l10n.spaceCloudFull;
    } else if (!ready) {
      body = l10n.spaceCloudUnavailable;
    } else {
      body = l10n.createProfileJoinHint;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StatusCard(
          title: l10n.spaceCloudStatusTitle,
          body: body,
          emphasize: quotaFull,
          secondaryLabel: l10n.sharedPlaceCardJoin,
          onSecondary: () => unawaited(
            SharedPlaceGuide.show(context, role: SharedPlaceRole.join),
          ),
        ),
        if (kDebugMode) ...[
          const SizedBox(height: AlmanacSpacing.md),
          const _DebugCloudKeysCard(),
        ],
      ],
    );
  }
}

class _DebugCloudKeysCard extends ConsumerStatefulWidget {
  const _DebugCloudKeysCard();

  @override
  ConsumerState<_DebugCloudKeysCard> createState() =>
      _DebugCloudKeysCardState();
}

class _DebugCloudKeysCardState extends ConsumerState<_DebugCloudKeysCard> {
  final _config = TextEditingController();

  @override
  void dispose() {
    _config.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlmanacCard(
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: EdgeInsets.zero,
        title: Text(l10n.sharedPlaceKeysTitle),
        children: [
          TextField(
            controller: _config,
            minLines: 4,
            maxLines: 8,
            decoration: InputDecoration(labelText: l10n.sharedPlaceKeysLabel),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () async {
                final parsed = FirebaseProjectConfig.tryParse(_config.text);
                if (parsed == null) {
                  AlmanacFeedback.showError(
                    context,
                    l10n.sharedPlaceKeysInvalid,
                  );
                  return;
                }
                await applyFirebaseProjectConfig(parsed);
                bumpFirebaseCloud(ref);
                if (!context.mounted) return;
                AlmanacFeedback.showSuccess(context, l10n.sharedPlaceKeysSaved);
              },
              child: Text(l10n.sharedPlaceSaveKeys),
            ),
          ),
        ],
      ),
    );
  }
}

/// Вкладка «Ещё»: та же карточка, без Server URL.
class WorkspaceMoreSection extends ConsumerWidget {
  const WorkspaceMoreSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const WorkspaceSyncSection();
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.title,
    required this.body,
    required this.emphasize,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
  });

  final String title;
  final String body;
  final bool emphasize;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: context.almanacColors.muted);
    return AlmanacCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: emphasize ? scheme.error : null,
            ),
          ),
          const SizedBox(height: AlmanacSpacing.xs),
          Text(
            body,
            style: muted?.copyWith(
              color: emphasize ? scheme.error : muted.color,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AlmanacSpacing.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(onPressed: onAction, child: Text(actionLabel!)),
            ),
          ],
          if (secondaryLabel != null && onSecondary != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: onSecondary,
                child: Text(secondaryLabel!),
              ),
            ),
        ],
      ),
    );
  }
}
