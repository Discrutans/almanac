import 'package:flutter/foundation.dart';

/// Ключи живого хрома, на которые указывает тур.
abstract final class OnboardingKeys {
  static const overlay = ValueKey<String>('onboarding-coach-overlay');
  static const skip = ValueKey<String>('onboarding-skip');
  static const next = ValueKey<String>('onboarding-next');
  static const done = ValueKey<String>('onboarding-done');
  static const modes = ValueKey<String>('onboarding-target-modes');
  static const body = ValueKey<String>('onboarding-target-body');
  static const createBar = ValueKey<String>('onboarding-target-create');
  static const inbox = ValueKey<String>('onboarding-target-inbox');
  static const settings = ValueKey<String>('onboarding-target-settings');
  static const filter = ValueKey<String>('onboarding-target-filter');
  static const collapse = ValueKey<String>('onboarding-target-collapse');
  static const today = ValueKey<String>('onboarding-target-today');
  static const inboxBody = ValueKey<String>('onboarding-target-inbox-body');
  static const settingsBody = ValueKey<String>(
    'onboarding-target-settings-body',
  );
}
