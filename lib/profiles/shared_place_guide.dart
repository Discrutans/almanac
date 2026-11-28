import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cloud/cloud_features.dart';
import '../cloud/firebase_bootstrap.dart';
import '../cloud/google_sign_in_errors.dart';
import '../cloud/space_invite.dart';
import '../cloud/space_quota.dart';
import '../cloud/space_types.dart';
import '../platform/app_signing.dart';
import '../core/localization/app_localizations.dart';
import '../core/theme/almanac_tokens.dart';
import '../core/ui/almanac_buttons.dart';
import '../core/ui/almanac_feedback.dart';
import '../core/ui/almanac_form_panel.dart';
import '../core/ui/almanac_link_text.dart';
import '../core/ui/almanac_sheets.dart';
import '../data/profiles/context_profile.dart';
import '../state/app_providers.dart';

enum SharedPlaceRole { owner, join }

/// Семья: открыть существующий общий или гид.
Future<void> openOrReuseFamily(
  BuildContext context,
  WidgetRef ref, {
  bool closeSheet = false,
}) {
  return _openOrReuseOwnedSpace(
    context,
    ref,
    kind: ProfileKind.collaborative,
    closeSheet: closeSheet,
  );
}

/// Запись: открыть существующую или гид. Одно своё облако — как у семьи.
Future<void> openOrReuseBooking(
  BuildContext context,
  WidgetRef ref, {
  bool closeSheet = false,
}) {
  return _openOrReuseOwnedSpace(
    context,
    ref,
    kind: ProfileKind.booking,
    closeSheet: closeSheet,
  );
}

Future<void> _openOrReuseOwnedSpace(
  BuildContext context,
  WidgetRef ref, {
  required ProfileKind kind,
  required bool closeSheet,
}) async {
  final l10n = AppLocalizations.of(context);
  final subscribed = ref.read(almanacEntitlementProvider).isOwnerSubscribed;
  final profiles = ref.read(contextProfilesProvider).profiles;
  final owned = ownedSharedCountOf(profiles);
  final canCreate = canUseCloudFeature(
    kind == ProfileKind.booking
        ? CloudFeature.createBooking
        : CloudFeature.createFamily,
    remoteReady: true,
    subscribed: subscribed,
    ownedSharedCount: owned,
  );
  if (!canCreate) {
    final target = _ownedReuseTarget(profiles, kind);
    if (target != null) {
      ref.read(contextProfilesProvider.notifier).select(target.id);
    }
    _snackAlreadyExists(context, l10n, closeSheet: closeSheet);
    return;
  }
  if (!isRemoteSpaceCloudReady()) {
    AlmanacFeedback.showError(context, l10n.spaceCloudUnavailable);
    return;
  }
  if (closeSheet) {
    final host = Navigator.of(context, rootNavigator: true).context;
    Navigator.of(context).pop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!host.mounted) return;
      unawaited(
        SharedPlaceGuide.show(host, role: SharedPlaceRole.owner, kind: kind),
      );
    });
    return;
  }
  await SharedPlaceGuide.show(context, role: SharedPlaceRole.owner, kind: kind);
}

ContextProfile? _ownedReuseTarget(
  Iterable<ContextProfile> profiles,
  ProfileKind kind,
) {
  for (final profile in profiles) {
    if (profile.kind == kind && profile.role == ProfileRole.owner) {
      return profile;
    }
  }
  for (final profile in profiles) {
    if (profile.kind != ProfileKind.personal &&
        profile.role == ProfileRole.owner) {
      return profile;
    }
  }
  return null;
}

void _snackAlreadyExists(
  BuildContext context,
  AppLocalizations l10n, {
  required bool closeSheet,
}) {
  final message = l10n.sharedCalendarAlreadyExists;
  if (!closeSheet) {
    AlmanacFeedback.showInfo(context, message);
    return;
  }
  final host = Navigator.of(context, rootNavigator: true).context;
  Navigator.of(context).pop();
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (host.mounted) AlmanacFeedback.showInfo(host, message);
  });
}

class SharedPlaceGuide {
  SharedPlaceGuide._();

  static Future<void> show(
    BuildContext context, {
    required SharedPlaceRole role,
    ProfileKind kind = ProfileKind.collaborative,
    SpaceInvite? invite,
    int? ownerStep,
  }) {
    final l10n = AppLocalizations.of(context);
    final title = role == SharedPlaceRole.join
        ? l10n.spaceJoinTitle
        : kind == ProfileKind.booking
        ? l10n.createSpaceBooking
        : l10n.createSpaceFamily;
    return showAlmanacSheet<void>(
      context: context,
      title: title,
      barrierDismissible: false,
      builder: (context) => _SharedPlaceBody(
        role: role,
        kind: kind,
        initialInvite: invite,
        ownerStep: ownerStep,
      ),
    );
  }
}

class _SharedPlaceBody extends ConsumerStatefulWidget {
  const _SharedPlaceBody({
    required this.role,
    required this.kind,
    this.initialInvite,
    this.ownerStep,
  });

  final SharedPlaceRole role;
  final ProfileKind kind;
  final SpaceInvite? initialInvite;
  final int? ownerStep;

  @override
  ConsumerState<_SharedPlaceBody> createState() => _SharedPlaceBodyState();
}

class _JoinExtraDraft {
  _JoinExtraDraft({String? id, String label = ''})
    : id = id ?? 'extra_${DateTime.now().microsecondsSinceEpoch}',
      controller = TextEditingController(text: label);

  final String id;
  final TextEditingController controller;

  void dispose() => controller.dispose();
}

class _SharedPlaceBodyState extends ConsumerState<_SharedPlaceBody> {
  late int _ownerStep;
  final _name = TextEditingController();
  final _ownerName = TextEditingController();
  final _link = TextEditingController();
  final _joinControllers = <String, TextEditingController>{};
  final _extraDrafts = <_JoinExtraDraft>[];
  List<SpaceJoinField> _fields = const [];
  String? _inviteCode;
  String? _inviteLink;
  var _busy = false;
  var _loadingFields = false;
  String? _formError;

  @override
  void initState() {
    super.initState();
    _ownerStep = widget.ownerStep ?? _defaultOwnerStep();
    final initial = widget.initialInvite;
    if (initial != null) {
      _link.text = encodeSpaceInvite(initial);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_loadJoinFields());
      });
    }
  }

  int _defaultOwnerStep() {
    if (canCreateSharedPlace()) return 4;
    return 0;
  }

  @override
  void dispose() {
    _name.dispose();
    _ownerName.dispose();
    _link.dispose();
    for (final controller in _joinControllers.values) {
      controller.dispose();
    }
    for (final draft in _extraDrafts) {
      draft.dispose();
    }
    super.dispose();
  }

  TextStyle? get _muted => Theme.of(
    context,
  ).textTheme.bodySmall?.copyWith(color: context.almanacColors.muted);

  Widget _primary(String label, VoidCallback? onPressed) {
    return SizedBox(
      width: double.infinity,
      height: AlmanacSizes.buttonHeight,
      child: FilledButton(onPressed: onPressed, child: Text(label)),
    );
  }

  Widget _formErrorBanner() {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: AlmanacRadius.control,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AlmanacSpacing.sm),
        child: Text(
          _formError!,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: scheme.onErrorContainer,
            height: 1.25,
          ),
        ),
      ),
    );
  }

  Future<void> _copyText(String text, String success) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    AlmanacFeedback.showSuccess(context, success);
  }

  String _cloudError(AppLocalizations l10n, Object error) {
    if (isSpaceQuotaError(error)) return l10n.spaceCloudFull;
    if (isSpaceSubscriptionError(error)) return l10n.cloudNeedsSubscription;
    if (_isMissingJoinField(error)) return l10n.spaceJoinNeedFields;
    if (isCloudPermissionError(error)) return l10n.spaceCloudNoAccess;
    final google = classifyGoogleSignInError(error);
    if (google != null) return googleOwnerSignInMessage(l10n, google);
    return error.toString();
  }

  bool _isMissingJoinField(Object error) {
    if (error is! ArgumentError) return false;
    return error.message.toString().startsWith('required:');
  }

  Future<void> _reportCloudError(AppLocalizations l10n, Object error) async {
    final issue = classifyGoogleSignInError(error);
    final message = issue == GoogleOwnerSignInIssue.canceled
        ? l10n.googleSignInCanceled
        : _cloudError(l10n, error);
    setState(() => _formError = message);
    if (issue == GoogleOwnerSignInIssue.canceled) return;
    if (_isMissingJoinField(error)) return;
    await _showCreateErrorDialog(l10n, message, issue: issue);
  }

  Future<void> _showCreateErrorDialog(
    AppLocalizations l10n,
    String message, {
    GoogleOwnerSignInIssue? issue,
  }) async {
    final fingerprint = issue == GoogleOwnerSignInIssue.accountReauth
        ? await appSigningSha1()
        : null;
    if (!mounted) return;
    var copied = false;
    await showDialog<void>(
      context: context,
      useRootNavigator: true,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setLocal) {
            final scheme = Theme.of(dialogContext).colorScheme;
            return AlertDialog(
              title: Text(
                issue == null
                    ? l10n.sharedPlaceCreateTitle
                    : l10n.googleSignInFailed,
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(message),
                    if (fingerprint != null) ...[
                      const SizedBox(height: AlmanacSpacing.md),
                      Text(
                        l10n.googleSignInSha1Hint,
                        style: Theme.of(dialogContext).textTheme.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: AlmanacSpacing.sm),
                      SelectableText(
                        fingerprint,
                        style: Theme.of(dialogContext).textTheme.bodySmall
                            ?.copyWith(fontFamily: 'monospace'),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: copied
                              ? null
                              : () async {
                                  await Clipboard.setData(
                                    ClipboardData(text: fingerprint),
                                  );
                                  setLocal(() => copied = true);
                                },
                          child: Text(
                            copied
                                ? l10n.googleSignInSha1Copied
                                : l10n.googleSignInCopySha1,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(l10n.done),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<InviteProjectApply?> _applyInvite(SpaceInvite parsed) async {
    final result = await applyInviteProject(parsed);
    if (result == InviteProjectApply.applied) {
      bumpFirebaseCloud(ref);
    }
    return result;
  }

  void _onInviteLinkChanged(String value) {
    final parsed = parseSpaceInviteText(value);
    if (parsed == null) return;
    final looksLikeLink =
        value.contains('://') ||
        value.contains('code=') ||
        value.contains('invite=');
    if (!looksLikeLink) return;
    if (parsed.code == _inviteCode) return;
    unawaited(_loadJoinFields());
  }

  Future<void> _loadJoinFields() async {
    if (_loadingFields) return;
    final l10n = AppLocalizations.of(context);
    final parsed = widget.initialInvite ?? parseSpaceInviteText(_link.text);
    if (parsed == null) {
      AlmanacFeedback.showError(context, l10n.spaceInviteInvalid);
      return;
    }
    final apply = await _applyInvite(parsed);
    if (!mounted) return;
    if (apply == InviteProjectApply.missingKeys) {
      AlmanacFeedback.showError(context, l10n.spaceInviteNeedNewLink);
      return;
    }
    if (apply == InviteProjectApply.conflict) {
      AlmanacFeedback.showError(context, l10n.spaceCloudOtherProject);
      return;
    }
    if (!isRemoteSpaceCloudReady()) {
      AlmanacFeedback.showError(context, l10n.spaceInviteNeedNewLink);
      return;
    }
    setState(() => _loadingFields = true);
    try {
      final cloud = ref.read(spaceCloudProvider);
      await cloud.signInSubscriber();
      final space = await cloud.spaceByInviteCode(parsed.code);
      if (!mounted) return;
      setState(() {
        _loadingFields = false;
        if (space == null) return;
        _inviteCode = parsed.code;
        _fields = normalizeSpaceJoinFields(space.joinFields);
        for (final field in _fields) {
          _joinControllers.putIfAbsent(field.id, TextEditingController.new);
        }
      });
      if (space == null) {
        AlmanacFeedback.showError(context, l10n.spaceInviteNotFound);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadingFields = false);
      await _reportCloudError(l10n, error);
    }
  }

  Future<void> _join() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    var loadedNow = false;
    var code = _inviteCode;
    if (code == null) {
      await _loadJoinFields();
      code = _inviteCode;
      loadedNow = true;
    }
    if (code == null || !mounted) return;
    if (loadedNow && _fields.isNotEmpty) {
      setState(() => _formError = null);
      return;
    }
    final missingRequired = _fields.any((field) {
      if (!field.required) return false;
      return (_joinControllers[field.id]?.text.trim() ?? '').isEmpty;
    });
    if (missingRequired) {
      setState(() => _formError = l10n.spaceJoinNeedFields);
      return;
    }
    setState(() => _busy = true);
    try {
      final cloud = ref.read(spaceCloudProvider);
      final fields = {
        for (final field in _fields)
          field.id: _joinControllers[field.id]?.text.trim() ?? '',
      };
      final space = await cloud.joinSpace(inviteCode: code, fields: fields);
      final name = memberDisplayName(fields, fallback: space.name);
      ref
          .read(contextProfilesProvider.notifier)
          .attachCloudSpace(
            spaceId: space.id,
            name: name,
            kind: space.kind,
            role: ProfileRole.member,
          );
      if (!mounted) return;
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      if (isSpaceQuotaError(error)) {
        ref.read(spaceQuotaNoticeProvider.notifier).state = true;
      }
      await _reportCloudError(l10n, error);
    }
  }

  Future<void> _createSpace() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    if (!canCreateSharedPlace()) {
      final message = needsWindowsGoogleClient && isRemoteSpaceCloudReady()
          ? l10n.spaceCloudNeedDesktopClient
          : l10n.spaceCloudUnavailable;
      setState(() => _formError = message);
      unawaited(_showCreateErrorDialog(l10n, message));
      return;
    }
    final ownerName = _ownerName.text.trim();
    if (ownerName.isEmpty) {
      setState(() => _formError = l10n.spaceOwnerNameNeed);
      return;
    }
    setState(() {
      _busy = true;
      _formError = null;
    });
    try {
      final cloud = ref.read(spaceCloudProvider);
      await cloud.signInOwner();
      await ref.read(entitlementControllerProvider).refreshFromCloud();
      if (!mounted) return;
      final subscribed = ref.read(almanacEntitlementProvider).isOwnerSubscribed;
      final owned = ownedSharedCountOf(
        ref.read(contextProfilesProvider).profiles,
      );
      if (!canUseCloudFeature(
        widget.kind == ProfileKind.booking
            ? CloudFeature.createBooking
            : CloudFeature.createFamily,
        remoteReady: isRemoteSpaceCloudReady(),
        subscribed: subscribed,
        ownedSharedCount: owned,
      )) {
        setState(() => _busy = false);
        if (widget.kind == ProfileKind.booking) {
          await openOrReuseBooking(context, ref, closeSheet: true);
        } else {
          await openOrReuseFamily(context, ref, closeSheet: true);
        }
        return;
      }
      final extras = [
        for (final draft in _extraDrafts)
          if (draft.controller.text.trim().isNotEmpty)
            SpaceJoinField(id: draft.id, label: draft.controller.text.trim()),
      ];
      final space = await cloud.createSpace(
        name: _name.text.trim().isEmpty
            ? (widget.kind == ProfileKind.booking
                  ? l10n.createSpaceBooking
                  : l10n.createSpaceFamily)
            : _name.text.trim(),
        kind: widget.kind,
        ownerName: ownerName,
        joinFields: [
          spaceJoinNameField(label: l10n.bookingFieldPresetName),
          ...extras,
        ],
      );
      await cloud.setSpaceFlags(
        space.id,
        bookingOpen: widget.kind == ProfileKind.booking,
        rosterOpen: subscribed,
      );
      ref
          .read(contextProfilesProvider.notifier)
          .attachCloudSpace(
            spaceId: space.id,
            name: space.name,
            kind: space.kind,
            role: ProfileRole.owner,
          );
      final link = encodeSpaceInvite(
        SpaceInvite(code: space.inviteCode, kind: space.kind, name: space.name),
      );
      await Clipboard.setData(ClipboardData(text: link));
      if (!mounted) return;
      setState(() {
        _busy = false;
        _inviteLink = link;
        _ownerStep = 5;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      if (isSpaceQuotaError(error)) {
        ref.read(spaceQuotaNoticeProvider.notifier).state = true;
      }
      await _reportCloudError(l10n, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.role == SharedPlaceRole.join) {
      return _joinPanel();
    }
    return _ownerPanel();
  }

  Widget _joinPanel() {
    final l10n = AppLocalizations.of(context);
    return AlmanacFormPanel(
      actions: _primary(l10n.spaceJoinSubmit, _busy ? null : _join),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.createProfileJoinHint, style: _muted),
          const SizedBox(height: AlmanacSpacing.md),
          TextField(
            controller: _link,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(labelText: l10n.spaceInviteLinkLabel),
            onChanged: _onInviteLinkChanged,
            onSubmitted: (_) => unawaited(_loadJoinFields()),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: _loadingFields ? null : _loadJoinFields,
              child: Text(l10n.spaceJoinLoadFields),
            ),
          ),
          if (_loadingFields) const LinearProgressIndicator(),
          if (_formError != null) ...[
            const SizedBox(height: AlmanacSpacing.sm),
            _formErrorBanner(),
          ],
          for (final field in _fields)
            Padding(
              padding: const EdgeInsets.only(top: AlmanacSpacing.sm),
              child: TextField(
                controller: _joinControllers[field.id],
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(labelText: field.label),
              ),
            ),
        ],
      ),
    );
  }

  Widget _ownerPanel() {
    final l10n = AppLocalizations.of(context);
    if (_inviteLink != null || _ownerStep >= 5) {
      return _stepInvite(l10n);
    }
    if (!canCreateSharedPlace()) {
      return _stepUnavailable(l10n);
    }
    return _stepCreate(l10n);
  }

  Widget _stepUnavailable(AppLocalizations l10n) {
    return AlmanacFormPanel(
      actions: AlmanacDoneButton(onPressed: () => Navigator.pop(context)),
      body: Text(l10n.spaceCloudUnavailable, style: _muted),
    );
  }

  void _addExtraDraft() {
    setState(() => _extraDrafts.add(_JoinExtraDraft()));
  }

  void _removeExtraDraft(int index) {
    setState(() {
      _extraDrafts.removeAt(index).dispose();
    });
  }

  Widget _stepCreate(AppLocalizations l10n) {
    return AlmanacFormPanel(
      actions: _primary(
        l10n.sharedPlaceCreateAction,
        _busy ? null : _createSpace,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.sharedPlaceGoogleOwner, style: _muted),
          const SizedBox(height: AlmanacSpacing.md),
          TextField(
            controller: _name,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(labelText: l10n.spaceNameLabel),
          ),
          const SizedBox(height: AlmanacSpacing.sm),
          TextField(
            controller: _ownerName,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(labelText: l10n.spaceOwnerNameLabel),
          ),
          const SizedBox(height: AlmanacSpacing.sm),
          Text(l10n.spaceJoinExtraFieldsHint, style: _muted),
          for (var i = 0; i < _extraDrafts.length; i++) ...[
            const SizedBox(height: AlmanacSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _extraDrafts[i].controller,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: l10n.spaceJoinExtraFieldLabel,
                    ),
                  ),
                ),
                AlmanacIconButton(
                  icon: Icons.close,
                  tooltip: l10n.delete,
                  variant: AlmanacIconButtonVariant.ghost,
                  onPressed: () => _removeExtraDraft(i),
                ),
              ],
            ),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _addExtraDraft,
              icon: const Icon(Icons.add),
              label: Text(l10n.spaceJoinAddField),
            ),
          ),
          if (_formError != null) ...[
            const SizedBox(height: AlmanacSpacing.md),
            _formErrorBanner(),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.sharedPlaceLater),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepInvite(AppLocalizations l10n) {
    final link = _inviteLink ?? '';
    return AlmanacFormPanel(
      actions: AlmanacDoneButton(onPressed: () => Navigator.pop(context)),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.createProfileShareTitle,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: AlmanacSpacing.sm),
          Text(l10n.spaceInvitePasteWhere, style: _muted),
          const SizedBox(height: AlmanacSpacing.md),
          AlmanacLinkText(link),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: link.isEmpty
                  ? null
                  : () => unawaited(_copyText(link, l10n.spaceInviteCopied)),
              icon: const Icon(Icons.copy_outlined),
              label: Text(l10n.spaceInviteCopyAction),
            ),
          ),
        ],
      ),
    );
  }
}
