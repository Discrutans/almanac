import 'package:flutter/material.dart';
import '../localization/app_localizations.dart';
import '../theme/almanac_tokens.dart';

/// Крупная кнопка-стрелка для навигации по периодам.
class AlmanacNavButton extends StatefulWidget {
  const AlmanacNavButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;

  @override
  State<AlmanacNavButton> createState() => _AlmanacNavButtonState();
}

class _AlmanacNavButtonState extends State<AlmanacNavButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final enabled = widget.onPressed != null;
    final button = GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
      onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
      onTap: widget.onPressed,
      child: AnimatedScale(
        scale: _pressed ? 0.9 : 1,
        duration: AlmanacDurations.instant,
        curve: AlmanacCurves.enter,
        child: AnimatedContainer(
          duration: AlmanacDurations.fast,
          width: AlmanacSizes.navButtonSize,
          height: AlmanacSizes.navButtonSize,
          decoration: BoxDecoration(
            color: enabled
                ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.85)
                : colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
            borderRadius: AlmanacRadius.control,
            boxShadow: enabled
                ? AlmanacElevation.subtleShadow(colorScheme)
                : null,
          ),
          child: Icon(
            widget.icon,
            size: 24,
            color: enabled
                ? colorScheme.onSurface
                : colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.tooltip,
      child: widget.tooltip == null
          ? button
          : Tooltip(message: widget.tooltip!, child: button),
    );
  }
}

/// Заливка квадратной иконки в хроме Almanac.
enum AlmanacIconButtonVariant {
  /// Розовый tint по умолчанию.
  accent,

  /// Серая подложка, как стрелки периода.
  surface,

  /// Без заливки — для плотных списков.
  ghost,
}

/// Иконка 44×44 с тактильным scale.
class AlmanacIconButton extends StatefulWidget {
  const AlmanacIconButton({
    super.key,
    this.icon,
    this.child,
    required this.onPressed,
    this.tooltip,
    this.variant = AlmanacIconButtonVariant.accent,
    this.badgeCount = 0,
    this.selected = false,
    this.iconColor,
  }) : assert(icon != null || child != null);

  final IconData? icon;
  final Widget? child;
  final VoidCallback? onPressed;
  final String? tooltip;
  final AlmanacIconButtonVariant variant;
  final int badgeCount;
  final bool selected;
  final Color? iconColor;

  @override
  State<AlmanacIconButton> createState() => _AlmanacIconButtonState();
}

class _AlmanacIconButtonState extends State<AlmanacIconButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final enabled = widget.onPressed != null;
    final selected = widget.selected && enabled;

    final colors = switch (widget.variant) {
      AlmanacIconButtonVariant.accent => (
        background: colorScheme.primary.withValues(
          alpha: enabled ? (selected ? 0.18 : 0.1) : 0.05,
        ),
        foreground: enabled
            ? (widget.iconColor ?? colorScheme.primary)
            : colorScheme.onSurfaceVariant,
      ),
      AlmanacIconButtonVariant.surface => (
        background: selected
            ? colorScheme.primary.withValues(alpha: 0.14)
            : colorScheme.surfaceContainerHighest.withValues(
                alpha: enabled ? 0.85 : 0.35,
              ),
        foreground: enabled
            ? (widget.iconColor ??
                  (selected ? colorScheme.primary : colorScheme.onSurface))
            : colorScheme.onSurfaceVariant,
      ),
      AlmanacIconButtonVariant.ghost => (
        background: selected
            ? colorScheme.primary.withValues(alpha: 0.1)
            : Colors.transparent,
        foreground: enabled
            ? (widget.iconColor ??
                  (selected ? colorScheme.primary : colorScheme.onSurface))
            : colorScheme.onSurfaceVariant,
      ),
    };
    final background = colors.background;
    final foreground = colors.foreground;

    Widget content =
        widget.child ?? Icon(widget.icon, size: 22, color: foreground);
    if (widget.badgeCount > 0) {
      content = Badge(label: Text('${widget.badgeCount}'), child: content);
    }

    final button = GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
      onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
      onTap: widget.onPressed,
      child: AnimatedScale(
        scale: _pressed ? 0.9 : 1,
        duration: AlmanacDurations.instant,
        child: AnimatedContainer(
          duration: AlmanacDurations.fast,
          width: AlmanacSizes.navButtonSize,
          height: AlmanacSizes.navButtonSize,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: background,
            borderRadius: AlmanacRadius.control,
            boxShadow:
                widget.variant == AlmanacIconButtonVariant.surface && enabled
                ? AlmanacElevation.subtleShadow(colorScheme)
                : null,
          ),
          child: content,
        ),
      ),
    );
    final labeled = Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      label: widget.tooltip,
      child: button,
    );
    if (widget.tooltip == null) return labeled;
    return Tooltip(message: widget.tooltip!, child: labeled);
  }
}

/// Компактная pill-кнопка «Сегодня» и подобные.
class AlmanacPillButton extends StatelessWidget {
  const AlmanacPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: AlmanacRadius.pill,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                colorScheme.primary,
                Color.lerp(colorScheme.primary, colorScheme.tertiary, 0.25)!,
              ],
            ),
            borderRadius: AlmanacRadius.pill,
            boxShadow: AlmanacElevation.selectedShadow(colorScheme),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AlmanacSpacing.md,
              vertical: AlmanacSpacing.xs + 2,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 16, color: colorScheme.onPrimary),
                  const SizedBox(width: AlmanacSpacing.xxs),
                ],
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: colorScheme.onPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Кнопка сохранения с индикатором загрузки для диалогов.
class AlmanacAsyncFilledButton extends StatelessWidget {
  const AlmanacAsyncFilledButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FilledButton(
      onPressed: isLoading ? null : onPressed,
      child: isLoading
          ? SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: scheme.onPrimary,
              ),
            )
          : Text(label),
    );
  }
}

/// Полноширинная первичная кнопка «Готово» в футере панели.
class AlmanacDoneButton extends StatelessWidget {
  const AlmanacDoneButton({super.key, required this.onPressed, this.label});

  final VoidCallback onPressed;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: AlmanacSizes.buttonHeight,
      child: FilledButton(
        onPressed: onPressed,
        child: Text(label ?? AppLocalizations.of(context).done),
      ),
    );
  }
}

/// Строка действия в hug-панели (хаб создания, меню даты).
class AlmanacSheetAction extends StatelessWidget {
  const AlmanacSheetAction({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AlmanacSpacing.xs),
      child: Material(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.62),
        borderRadius: AlmanacRadius.card,
        child: InkWell(
          onTap: onTap,
          borderRadius: AlmanacRadius.card,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AlmanacSpacing.sm,
              vertical: AlmanacSpacing.sm,
            ),
            child: Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.12),
                    borderRadius: AlmanacRadius.control,
                  ),
                  child: SizedBox(
                    width: AlmanacSizes.navButtonSize,
                    height: AlmanacSizes.navButtonSize,
                    child: Icon(icon, color: scheme.primary),
                  ),
                ),
                const SizedBox(width: AlmanacSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: scheme.outline),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Горизонтальный ряд action-кнопок для диалогов.
class AlmanacDialogActions extends StatelessWidget {
  const AlmanacDialogActions({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.end,
      spacing: AlmanacSpacing.xs,
      runSpacing: AlmanacSpacing.xs,
      children: children,
    );
  }
}
