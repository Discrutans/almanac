import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/almanac_tokens.dart';
import '../../../core/ui/almanac_avatar.dart';
import '../../../core/ui/almanac_card.dart';
import '../../../core/ui/almanac_fit_text.dart';
import '../../../core/ui/almanac_time_field.dart';
import '../../../data/profiles/context_profile.dart';
import '../chrome/almanac_mini_color_picker.dart';

/// Единый стиль полей формы создания записи.
InputDecoration eventFormInputDecoration(
  BuildContext context, {
  String? labelText,
  String? hintText,
  bool alignLabelWithHint = false,
  Widget? suffixIcon,
}) {
  return InputDecoration(
    labelText: labelText,
    hintText: hintText,
    alignLabelWithHint: alignLabelWithHint,
    suffixIcon: suffixIcon,
  );
}

/// Текстовое поле формы с общим оформлением.
class EventFormTextField extends StatelessWidget {
  const EventFormTextField({
    super.key,
    required this.controller,
    this.labelText,
    this.hintText,
    this.helperText,
    this.helperMaxLines,
    this.autofocus = false,
    this.minLines = 1,
    this.maxLines = 1,
    this.alignLabelWithHint = false,
    this.keyboardType,
    this.inputFormatters,
    this.onChanged,
  });

  final TextEditingController controller;
  final String? labelText;
  final String? hintText;
  final String? helperText;
  final int? helperMaxLines;
  final bool autofocus;
  final int minLines;
  final int? maxLines;
  final bool alignLabelWithHint;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      autofocus: autofocus,
      minLines: minLines,
      maxLines: maxLines,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      onChanged: onChanged,
      style: Theme.of(context).textTheme.bodyMedium,
      decoration: eventFormInputDecoration(
        context,
        labelText: labelText,
        hintText: hintText,
        alignLabelWithHint: alignLabelWithHint,
      ).copyWith(helperText: helperText, helperMaxLines: helperMaxLines),
    );
  }
}

class EventColorSection extends StatelessWidget {
  const EventColorSection({
    super.key,
    required this.color,
    required this.onChanged,
    this.compact = false,
  });

  final Color color;
  final ValueChanged<Color> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!compact)
          Text(
            AppLocalizations.of(context).color,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        if (!compact) const SizedBox(height: AlmanacSpacing.xxs),
        AlmanacMiniColorPicker(color: color, onChanged: onChanged),
      ],
    );
  }
}

class EventMoreOptionsButton extends StatelessWidget {
  const EventMoreOptionsButton({
    super.key,
    required this.expanded,
    required this.onPressed,
  });

  final bool expanded;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextButton.icon(
      style: TextButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: AlmanacSpacing.xxs),
      ),
      onPressed: onPressed,
      icon: Icon(expanded ? Icons.expand_less : Icons.expand_more, size: 18),
      label: Text(
        expanded ? l10n.hideMoreOptions : l10n.showMoreOptions,
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    );
  }
}

/// Боковая ячейка формы: профиль, весь день, колокольчик, лоток, закрытие.
class EventFormSideChip extends StatelessWidget {
  const EventFormSideChip({
    super.key,
    this.icon,
    this.label,
    this.child,
    this.selected = false,
    this.color,
    this.onTap,
    this.onLongPress,
    this.tooltip,
  });

  static const double width = 72;

  final IconData? icon;
  final String? label;
  final Widget? child;
  final bool selected;
  final Color? color;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final highlight = context.profileHighlight;
    final fill = selected
        ? (color ?? highlight.accentEnd)
        : scheme.surfaceContainerHighest.withValues(alpha: 0.65);
    final onFill = selected ? AlmanacBrand.onFill(fill) : scheme.onSurface;
    final content =
        child ??
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AlmanacSpacing.xs),
          child: label == null
              ? Icon(icon, size: 18, color: onFill)
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) Icon(icon, size: 18, color: onFill),
                    if (icon != null) const SizedBox(height: 2),
                    AlmanacFitText(
                      text: label!,
                      alignment: Alignment.center,
                      style: Theme.of(context).textTheme.labelSmall!.copyWith(
                        color: onFill,
                        fontWeight: FontWeight.w700,
                        height: 1.1,
                      ),
                    ),
                  ],
                ),
        );
    final box = SizedBox(
      width: width,
      height: AlmanacFieldLayout.height,
      child: Center(child: content),
    );
    Widget chip = Material(
      color: fill,
      borderRadius: AlmanacRadius.input,
      child: onTap == null && onLongPress == null
          ? box
          : InkWell(
              onTap: onTap,
              onLongPress: onLongPress,
              borderRadius: AlmanacRadius.input,
              child: box,
            ),
    );
    if (tooltip != null) {
      chip = Tooltip(message: tooltip!, child: chip);
    }
    return chip;
  }
}

/// Выбор профиля для новой записи.
class EventFormProfilePicker extends StatelessWidget {
  const EventFormProfilePicker({
    super.key,
    required this.profiles,
    required this.selectedProfileId,
    required this.onChanged,
    this.compact = false,
  });

  final List<ContextProfile> profiles;
  final String selectedProfileId;
  final ValueChanged<String> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (profiles.length <= 1) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    if (compact) {
      final selected = profiles.firstWhere(
        (profile) => profile.id == selectedProfileId,
        orElse: () => profiles.first,
      );
      final fill = selected.accentColor;
      return PopupMenuButton<String>(
        tooltip: l10n.entryProfileLabel,
        padding: EdgeInsets.zero,
        initialValue: selectedProfileId,
        onSelected: onChanged,
        itemBuilder: (context) => [
          for (final profile in profiles)
            PopupMenuItem(
              value: profile.id,
              child: _ProfileMenuRow(profile: profile),
            ),
        ],
        child: EventFormSideChip(
          selected: true,
          color: fill,
          child: Icon(
            Icons.star_rounded,
            size: 22,
            color: AlmanacBrand.onFill(fill),
          ),
        ),
      );
    }

    return DropdownButtonFormField<String>(
      initialValue: selectedProfileId,
      isExpanded: true,
      borderRadius: AlmanacFieldLayout.dropdownMenu,
      style: Theme.of(context).textTheme.bodyMedium,
      decoration: eventFormInputDecoration(
        context,
        labelText: l10n.entryProfileLabel,
      ),
      items: [
        for (final profile in profiles)
          DropdownMenuItem(
            value: profile.id,
            child: _ProfileMenuRow(profile: profile),
          ),
      ],
      selectedItemBuilder: (context) => [
        for (final profile in profiles)
          Align(
            alignment: Alignment.centerLeft,
            child: _ProfileMenuRow(profile: profile, dense: true),
          ),
      ],
      onChanged: (value) {
        if (value == null) return;
        onChanged(value);
      },
    );
  }
}

class _ProfileMenuRow extends StatelessWidget {
  const _ProfileMenuRow({required this.profile, this.dense = false});

  final ContextProfile profile;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        AlmanacProfileAvatar(
          name: profile.name,
          seedColor: profile.accentColor,
          size: AlmanacAvatarSize.sm,
        ),
        const SizedBox(width: AlmanacSpacing.xxs),
        Expanded(
          child: Text(
            profile.name,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}

/// Дата и опционально время начала или окончания.
class EventFormDateTimeRow extends StatelessWidget {
  const EventFormDateTimeRow({
    super.key,
    required this.dateLabel,
    required this.date,
    required this.onDateTap,
    this.timeController,
    this.timeLabel,
    this.timeOptional = false,
  });

  final String dateLabel;
  final DateTime date;
  final VoidCallback onDateTap;
  final TextEditingController? timeController;
  final String? timeLabel;
  final bool timeOptional;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dateText = l10n.eventFormDateLabel(date);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: timeController == null ? 1 : 5,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onDateTap,
              borderRadius: AlmanacRadius.input,
              child: InputDecorator(
                decoration: eventFormInputDecoration(
                  context,
                  labelText: dateLabel,
                  suffixIcon: IconButton(
                    onPressed: onDateTap,
                    icon: const Icon(Icons.calendar_today_outlined, size: 18),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                  ),
                ),
                child: Text(
                  dateText,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ),
          ),
        ),
        if (timeController != null) ...[
          const SizedBox(width: AlmanacSpacing.xs),
          Expanded(
            flex: 3,
            child: AlmanacTimeField(
              controller: timeController!,
              label:
                  timeLabel ??
                  (timeOptional ? l10n.endTimeOptional : l10n.startTime),
              helperText: '',
            ),
          ),
        ],
      ],
    );
  }
}

/// Dropdown с общим оформлением формы.
class EventFormDropdownField<T> extends StatelessWidget {
  const EventFormDropdownField({
    super.key,
    required this.value,
    required this.labelText,
    required this.items,
    required this.onChanged,
  });

  final T value;
  final String labelText;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<T>(
      initialValue: value,
      isExpanded: true,
      borderRadius: AlmanacFieldLayout.dropdownMenu,
      style: Theme.of(context).textTheme.bodyMedium,
      decoration: eventFormInputDecoration(context, labelText: labelText),
      items: items,
      onChanged: onChanged,
    );
  }
}

/// Карточка полей формы в стиле настроек.
class EventFormCard extends StatelessWidget {
  const EventFormCard({
    super.key,
    required this.children,
    this.gap = AlmanacSpacing.sm,
  });

  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return AlmanacCard(
      elevated: false,
      margin: const EdgeInsets.only(bottom: AlmanacSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) SizedBox(height: gap),
            children[i],
          ],
        ],
      ),
    );
  }
}
