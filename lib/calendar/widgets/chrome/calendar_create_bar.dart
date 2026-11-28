import 'package:flutter/material.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/almanac_tokens.dart';

/// Проверено 2026-11-03: не менять без явного запроса.
/// Единственная кнопка создания записи внизу экрана (не перекрывает карточки).
class CalendarCreateBar extends StatelessWidget {
  const CalendarCreateBar({
    super.key,
    required this.onPressed,
    this.label,
    this.icon = Icons.add_rounded,
    this.onClear,
    this.clearTooltip,
    this.prominent = true,
    this.enabled = true,
  });

  static const clearButtonKey = ValueKey('create-bar-clear-slot');

  final VoidCallback onPressed;
  final String? label;
  final IconData? icon;
  final VoidCallback? onClear;
  final String? clearTooltip;
  final bool prominent;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final highlight = context.profileHighlight;
    final scheme = Theme.of(context).colorScheme;
    final fill = !enabled
        ? scheme.surfaceContainerHighest
        : prominent
        ? highlight.accentEnd
        : scheme.surfaceContainerHighest;
    final onFill = !enabled
        ? scheme.onSurfaceVariant
        : prominent
        ? scheme.onPrimary
        : scheme.onSurface;

    final createButton = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onPressed : null,
        borderRadius: AlmanacRadius.control,
        child: Ink(
          height: AlmanacSizes.buttonHeight,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: AlmanacRadius.control,
            boxShadow: prominent
                ? [
                    BoxShadow(
                      color: highlight.accentEnd.withValues(alpha: 0.22),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          padding: const EdgeInsets.symmetric(horizontal: AlmanacSpacing.md),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, color: onFill),
                const SizedBox(width: AlmanacSpacing.xs),
              ],
              Flexible(
                child: Text(
                  label ?? l10n.addEvent,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: onFill,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AlmanacSpacing.md,
        AlmanacSpacing.xs,
        AlmanacSpacing.md,
        AlmanacSpacing.sm,
      ),
      child: Row(
        children: [
          Expanded(child: createButton),
          if (onClear != null) ...[
            const SizedBox(width: AlmanacSpacing.xs),
            Tooltip(
              message: clearTooltip ?? l10n.clearWeekSlotTooltip,
              child: Material(
                color: scheme.surfaceContainerHighest,
                borderRadius: AlmanacRadius.control,
                child: InkWell(
                  key: clearButtonKey,
                  onTap: onClear,
                  borderRadius: AlmanacRadius.control,
                  child: SizedBox(
                    width: AlmanacSizes.buttonHeight,
                    height: AlmanacSizes.buttonHeight,
                    child: Icon(Icons.close_rounded, color: scheme.onSurface),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
