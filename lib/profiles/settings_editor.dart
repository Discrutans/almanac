part of 'settings_sheet.dart';

class _ThemeSection extends ConsumerStatefulWidget {
  const _ThemeSection({
    required this.accentColor,
    required this.onAccentChanged,
  });

  final Color accentColor;
  final ValueChanged<Color> onAccentChanged;

  @override
  ConsumerState<_ThemeSection> createState() => _ThemeSectionState();
}

class _ThemeSectionState extends ConsumerState<_ThemeSection> {
  var _showFullPicker = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final themeMode = ref.watch(
      contextProfilesProvider.select((state) => state.active.themeMode),
    );
    final presets = ref.watch(accentPresetColorsProvider);
    final notifier = ref.read(contextProfilesProvider.notifier);
    final selectedArgb = widget.accentColor.toARGB32();
    final presetColors = [
      ...presets,
      if (!presets.any((color) => color.toARGB32() == selectedArgb))
        widget.accentColor,
    ];

    return AlmanacCard(
      elevated: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.themeMainProfileTitle,
            style: AlmanacSettingsType.cardTitle(context),
          ),
          AlmanacGap.xs,
          AlmanacSegmentedBar<ThemeMode>(
            values: const [ThemeMode.light, ThemeMode.dark, ThemeMode.system],
            selected: themeMode,
            onChanged: (value) => notifier.updateTheme(themeMode: value),
            labelOf: (value) => switch (value) {
              ThemeMode.light => l10n.themeLight,
              ThemeMode.dark => l10n.themeDark,
              ThemeMode.system => l10n.themeSystem,
            },
            iconOf: (value) => switch (value) {
              ThemeMode.light => Icons.light_mode,
              ThemeMode.dark => Icons.dark_mode,
              ThemeMode.system => Icons.settings_brightness,
            },
          ),
          const SizedBox(height: AlmanacSpacing.sm),
          Text(
            l10n.themeAccentLabel,
            style: AlmanacSettingsType.fieldLabel(context),
          ),
          const SizedBox(height: AlmanacSpacing.xs),
          Wrap(
            spacing: AlmanacSpacing.xs,
            runSpacing: AlmanacSpacing.xs,
            children: [
              for (final color in presetColors)
                _AccentPresetSwatch(
                  color: color,
                  selected: color.toARGB32() == selectedArgb,
                  onTap: () => widget.onAccentChanged(color),
                ),
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () =>
                  setState(() => _showFullPicker = !_showFullPicker),
              child: Text(
                _showFullPicker ? l10n.hideMoreOptions : l10n.showMoreOptions,
              ),
            ),
          ),
          if (_showFullPicker) ...[
            AlmanacMiniColorPicker(
              color: widget.accentColor,
              onChanged: widget.onAccentChanged,
            ),
            const SizedBox(height: AlmanacSpacing.xxs),
          ],
          Text(l10n.themeAccentHint, style: AlmanacSettingsType.hint(context)),
        ],
      ),
    );
  }
}

class _AccentPresetSwatch extends StatelessWidget {
  const _AccentPresetSwatch({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: AlmanacRadius.control,
            border: Border.all(
              color: selected
                  ? scheme.onSurface
                  : scheme.outlineVariant.withValues(alpha: 0.35),
              width: selected ? 2 : 1,
            ),
          ),
          child: SizedBox(
            width: 36,
            height: 36,
            child: selected
                ? Icon(
                    Icons.check_rounded,
                    size: 16,
                    color: AlmanacBrand.onFill(color),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}
