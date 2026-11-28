import 'package:flutter/material.dart';

import '../calendar/calendar_types.dart';
import '../core/localization/app_localizations.dart';
import 'onboarding_keys.dart';

/// Какой живой экран должен быть под подсказкой.
enum OnboardingChrome { calendar, inbox, settings }

/// Жест поверх настоящего контрола.
enum OnboardingMotion { none, tap, drag, swipe }

/// Куда светит спотлайт.
enum OnboardingFocus { modes, body, create, inbox, filter, collapse, settings }

/// Один шаг: живой экран, жест и текст «что это делает».
class OnboardingSlide {
  const OnboardingSlide({
    required this.focus,
    required this.motion,
    required this.chrome,
    required this.title,
    required this.body,
    this.mode,
    this.agendaBoard,
  });

  final OnboardingFocus focus;
  final OnboardingMotion motion;
  final OnboardingChrome chrome;
  final CalendarMode? mode;
  final bool? agendaBoard;
  final String title;
  final String body;

  Key get targetKey => switch (focus) {
    OnboardingFocus.modes => OnboardingKeys.modes,
    OnboardingFocus.body => OnboardingKeys.body,
    OnboardingFocus.create => OnboardingKeys.createBar,
    OnboardingFocus.inbox => OnboardingKeys.inboxBody,
    OnboardingFocus.filter => OnboardingKeys.filter,
    OnboardingFocus.collapse => OnboardingKeys.collapse,
    OnboardingFocus.settings => OnboardingKeys.settingsBody,
  };

  List<Key> get fallbackKeys => switch (focus) {
    OnboardingFocus.inbox => [OnboardingKeys.inbox, OnboardingKeys.body],
    OnboardingFocus.settings => [OnboardingKeys.settings, OnboardingKeys.body],
    OnboardingFocus.filter ||
    OnboardingFocus.collapse => [OnboardingKeys.modes, OnboardingKeys.body],
    OnboardingFocus.modes || OnboardingFocus.create => [OnboardingKeys.body],
    OnboardingFocus.body => const [],
  };

  bool get tightenSpotlight =>
      focus == OnboardingFocus.body ||
      focus == OnboardingFocus.inbox ||
      focus == OnboardingFocus.settings;
}

List<OnboardingSlide> onboardingSlides(AppLocalizations l10n) {
  return [
    OnboardingSlide(
      focus: OnboardingFocus.modes,
      motion: OnboardingMotion.tap,
      chrome: OnboardingChrome.calendar,
      title: l10n.onboardingWelcomeTitle,
      body: l10n.onboardingWelcomeBody,
    ),
    OnboardingSlide(
      focus: OnboardingFocus.body,
      motion: OnboardingMotion.tap,
      chrome: OnboardingChrome.calendar,
      mode: CalendarMode.month,
      title: l10n.onboardingMonthTitle,
      body: l10n.onboardingMonthBody,
    ),
    OnboardingSlide(
      focus: OnboardingFocus.body,
      motion: OnboardingMotion.drag,
      chrome: OnboardingChrome.calendar,
      mode: CalendarMode.week,
      title: l10n.onboardingWeekTitle,
      body: l10n.onboardingWeekBody,
    ),
    OnboardingSlide(
      focus: OnboardingFocus.body,
      motion: OnboardingMotion.swipe,
      chrome: OnboardingChrome.calendar,
      mode: CalendarMode.agenda,
      agendaBoard: true,
      title: l10n.onboardingCardsTitle,
      body: l10n.onboardingCardsBody,
    ),
    OnboardingSlide(
      focus: OnboardingFocus.collapse,
      motion: OnboardingMotion.swipe,
      chrome: OnboardingChrome.calendar,
      mode: CalendarMode.agenda,
      agendaBoard: false,
      title: l10n.onboardingAgendaTitle,
      body: l10n.onboardingAgendaBody,
    ),
    OnboardingSlide(
      focus: OnboardingFocus.body,
      motion: OnboardingMotion.tap,
      chrome: OnboardingChrome.calendar,
      mode: CalendarMode.year,
      title: l10n.onboardingYearTitle,
      body: l10n.onboardingYearBody,
    ),
    OnboardingSlide(
      focus: OnboardingFocus.create,
      motion: OnboardingMotion.tap,
      chrome: OnboardingChrome.calendar,
      title: l10n.onboardingCreateTitle,
      body: l10n.onboardingCreateBody,
    ),
    OnboardingSlide(
      focus: OnboardingFocus.inbox,
      motion: OnboardingMotion.tap,
      chrome: OnboardingChrome.inbox,
      title: l10n.onboardingInboxTitle,
      body: l10n.onboardingInboxBody,
    ),
    OnboardingSlide(
      focus: OnboardingFocus.filter,
      motion: OnboardingMotion.tap,
      chrome: OnboardingChrome.calendar,
      title: l10n.onboardingFilterTitle,
      body: l10n.onboardingFilterBody,
    ),
    OnboardingSlide(
      focus: OnboardingFocus.settings,
      motion: OnboardingMotion.tap,
      chrome: OnboardingChrome.settings,
      title: l10n.onboardingSpacesTitle,
      body: l10n.onboardingSpacesBody,
    ),
  ];
}
