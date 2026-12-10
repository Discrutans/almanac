import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:app_links/app_links.dart';
import '../../calendar/calendar_screen.dart';
import '../../cloud/space_invite.dart';
import '../../profiles/group_plan_sheet.dart';
import '../../profiles/shared_place_guide.dart';
import 'deep_link.dart';

/// Роутер создаётся один раз — без лишних rebuild MaterialApp.
final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    routes: [
      GoRoute(
        path: '/',
        name: 'calendar',
        builder: (context, state) => const CalendarScreen(),
      ),
      GoRoute(
        path: '/join/:token',
        name: 'join',
        redirect: (context, state) => '/',
      ),
      GoRoute(
        path: '/book/:token',
        name: 'booking_public',
        redirect: (context, state) => '/',
      ),
      GoRoute(
        path: '/plan/:token',
        name: 'group_plan_public',
        redirect: (context, state) => '/',
      ),
    ],
  );
});

/// Listens for incoming deep links and navigates into SpaceCloud routes.
class DeepLinkListener extends ConsumerStatefulWidget {
  const DeepLinkListener({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<DeepLinkListener> createState() => _DeepLinkListenerState();
}

class _DeepLinkListenerState extends ConsumerState<DeepLinkListener> {
  final _appLinks = AppLinks();
  StreamSubscription<Uri>? _linkSub;

  @override
  void initState() {
    super.initState();
    _linkSub = _appLinks.uriLinkStream.listen(_handleUri);
    unawaited(_handleInitialLink());
  }

  @override
  void dispose() {
    unawaited(_linkSub?.cancel());
    super.dispose();
  }

  Future<void> _handleInitialLink() async {
    final initial = await _appLinks.getInitialLink();
    if (!mounted || initial == null) return;
    _handleUri(initial);
  }

  void _openOnCalendar(void Function(BuildContext context) open) {
    ref.read(appRouterProvider).go('/');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = ref
          .read(appRouterProvider)
          .routerDelegate
          .navigatorKey
          .currentContext;
      if (context != null && context.mounted) open(context);
    });
  }

  void _handleUri(Uri uri) {
    final spaceInvite = parseSpaceInvite(uri);
    if (spaceInvite != null) {
      _openOnCalendar(
        (context) => SharedPlaceGuide.show(
          context,
          role: SharedPlaceRole.join,
          invite: spaceInvite,
        ),
      );
      return;
    }

    final bookInvite = parseBookSpaceInvite(uri);
    if (bookInvite != null) {
      _openOnCalendar(
        (context) => SharedPlaceGuide.show(
          context,
          role: SharedPlaceRole.join,
          invite: bookInvite,
        ),
      );
      return;
    }

    final planToken = parseGroupPlanToken(uri);
    if (planToken != null) {
      _openOnCalendar(
        (context) => GroupPlanVoteSheet.show(context, token: planToken),
      );
      return;
    }

    final link = parseSessionDeepLink(uri);
    if (link == null) return;
    ref.read(appRouterProvider).go('/');
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
