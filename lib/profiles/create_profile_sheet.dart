import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/localization/app_localizations.dart';
import '../core/theme/almanac_tokens.dart';
import '../core/ui/almanac_sheets.dart';
import '../data/profiles/profile_kind.dart';
import '../state/app_providers.dart';
import 'shared_place_guide.dart';

enum _CreateStep { home, personal }

/// Создание: личный сразу; общий / запись / по ссылке — гид общего места.
class CreateProfileSheet extends ConsumerStatefulWidget {
  const CreateProfileSheet({super.key});

  static Future<void> show(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return showAlmanacSheet<void>(
      context: context,
      title: l10n.createProfile,
      child: const CreateProfileSheet(),
    );
  }

  @override
  ConsumerState<CreateProfileSheet> createState() => _CreateProfileSheetState();
}

class _CreateProfileSheetState extends ConsumerState<CreateProfileSheet> {
  var _step = _CreateStep.home;
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String get _profileName {
    final l10n = AppLocalizations.of(context);
    final typed = _name.text.trim();
    if (typed.isNotEmpty) return typed;
    return l10n.newProfile;
  }

  void _openAfterClose(Future<void> Function(BuildContext host) open) {
    final host = Navigator.of(context, rootNavigator: true).context;
    Navigator.of(context).pop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (host.mounted) unawaited(open(host));
    });
  }

  void _openFamily() {
    unawaited(openOrReuseFamily(context, ref, closeSheet: true));
  }

  void _openBooking() {
    unawaited(openOrReuseBooking(context, ref, closeSheet: true));
  }

  Future<void> _createPersonal() async {
    ref
        .read(contextProfilesProvider.notifier)
        .create(_profileName, kind: ProfileKind.personal);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (_step) {
      _CreateStep.home => _home(l10n),
      _CreateStep.personal => _personal(l10n),
    };
  }

  Widget _home(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ChoiceTile(
          title: l10n.profileKindPersonal,
          subtitle: l10n.createProfileOnDeviceHint,
          icon: Icons.phone_android_outlined,
          onTap: () => setState(() => _step = _CreateStep.personal),
        ),
        _ChoiceTile(
          title: l10n.createSpaceFamily,
          subtitle: l10n.profileKindCollaborativeHint,
          icon: Icons.groups_outlined,
          onTap: _openFamily,
        ),
        _ChoiceTile(
          title: l10n.createSpaceBooking,
          subtitle: l10n.profileKindBookingHint,
          icon: Icons.event_available_outlined,
          onTap: _openBooking,
        ),
        _ChoiceTile(
          title: l10n.joinByInviteLink,
          subtitle: l10n.createProfileJoinHint,
          icon: Icons.link,
          onTap: () => _openAfterClose(
            (host) => SharedPlaceGuide.show(host, role: SharedPlaceRole.join),
          ),
        ),
      ],
    );
  }

  Widget _personal(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _name,
          decoration: InputDecoration(labelText: l10n.title),
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _createPersonal(),
        ),
        const SizedBox(height: AlmanacSpacing.md),
        FilledButton(
          onPressed: _createPersonal,
          child: Text(l10n.createProfile),
        ),
        TextButton(
          onPressed: () => setState(() => _step = _CreateStep.home),
          child: Text(l10n.createProfileBack),
        ),
      ],
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AlmanacSpacing.xxs),
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(subtitle),
        onTap: onTap,
        shape: const RoundedRectangleBorder(
          borderRadius: AlmanacFieldLayout.highlightRadius,
        ),
      ),
    );
  }
}
