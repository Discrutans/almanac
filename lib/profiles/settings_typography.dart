import 'package:flutter/material.dart';

import '../core/theme/almanac_tokens.dart';

/// Роли текста настроек — те же, что у карточек, списков и сегментов приложения.
abstract final class AlmanacSettingsType {
  /// Подпись группы: «Вид», «Уведомления», «Обмен».
  static TextStyle? sectionTitle(BuildContext context) {
    return Theme.of(context).textTheme.labelSmall?.copyWith(
      color: context.almanacColors.muted,
      letterSpacing: 0.8,
    );
  }

  /// Заголовок внутри карточки: «Язык», «Недельная сетка».
  static TextStyle? cardTitle(BuildContext context) {
    return Theme.of(context).textTheme.titleSmall;
  }

  /// Подпись поля: «Акцент».
  static TextStyle? fieldLabel(BuildContext context) {
    return Theme.of(context).textTheme.labelLarge;
  }

  /// Подсказка и вторичный текст.
  static TextStyle? hint(BuildContext context) {
    return Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: context.almanacColors.muted);
  }

  /// Хвостовое значение строки (счётчик, статус).
  static TextStyle? trailing(BuildContext context) {
    return Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
  }

  static TextTheme _geometry(ThemeData base) => base.typography.englishLike;

  /// Тема настроек: строки ListTile как titleSmall / bodySmall, не bodyLarge.
  static ThemeData apply(ThemeData base) {
    final colors =
        base.extension<AlmanacColors>() ?? AlmanacColors.of(base.colorScheme);
    final geometry = _geometry(base);
    final titleSmall = geometry.titleSmall?.merge(base.textTheme.titleSmall);
    final bodySmall = geometry.bodySmall?.merge(base.textTheme.bodySmall);
    return base.copyWith(
      listTileTheme: base.listTileTheme.copyWith(
        titleTextStyle: titleSmall,
        subtitleTextStyle: bodySmall?.copyWith(color: colors.muted),
        leadingAndTrailingTextStyle: bodySmall?.copyWith(
          color: base.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  /// Вешает роли строк после [Theme], чтобы кегли textTheme уже были заданы.
  static Widget wrap({required Widget child}) {
    return Builder(
      builder: (context) {
        final theme = Theme.of(context);
        final geometry = _geometry(theme);
        return ListTileTheme(
          data: theme.listTileTheme.copyWith(
            titleTextStyle: geometry.titleSmall?.merge(
              theme.textTheme.titleSmall,
            ),
            subtitleTextStyle: geometry.bodySmall?.merge(hint(context)),
            leadingAndTrailingTextStyle: geometry.bodySmall?.merge(
              trailing(context),
            ),
          ),
          child: child,
        );
      },
    );
  }
}
