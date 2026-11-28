import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/almanac_tokens.dart';

class AlmanacWheelPickerColumn {
  const AlmanacWheelPickerColumn({
    required this.itemCount,
    required this.selected,
    required this.label,
    this.looping = true,
    this.padDigits = 2,
  });

  final int itemCount;
  final int selected;
  final String label;
  final bool looping;
  final int padDigits;
}

/// Проверено 2026-11-03: не менять без явного запроса.
/// Компактная карточка барабанов: одна обводка выбора, крупные цифры, OK / Отмена.
class AlmanacWheelPickerDialog extends StatefulWidget {
  const AlmanacWheelPickerDialog({
    super.key,
    required this.columns,
    this.title,
    this.colonBetween = false,
  });

  static const panelKey = ValueKey<String>('almanac-wheel-picker');

  final String? title;
  final List<AlmanacWheelPickerColumn> columns;
  final bool colonBetween;

  @override
  State<AlmanacWheelPickerDialog> createState() =>
      _AlmanacWheelPickerDialogState();
}

class _AlmanacWheelPickerDialogState extends State<AlmanacWheelPickerDialog> {
  static const _itemExtent = 46.0;
  static const _wheelHeight = 230.0;

  late List<int> _selected;
  late List<FixedExtentScrollController> _controllers;

  @override
  void initState() {
    super.initState();
    _selected = [
      for (final column in widget.columns)
        column.selected.clamp(0, column.itemCount - 1),
    ];
    _controllers = [
      for (var i = 0; i < widget.columns.length; i++)
        FixedExtentScrollController(initialItem: _selected[i]),
    ];
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _submit() => Navigator.of(context).pop(List<int>.from(_selected));

  Widget _colon(ColorScheme scheme) {
    return SizedBox(
      width: 18,
      child: Text(
        ':',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: scheme.onSurface,
          fontSize: 26,
          fontWeight: FontWeight.w600,
          height: 1,
        ),
      ),
    );
  }

  Widget _colonSpacer() => const SizedBox(width: 18);

  @override
  Widget build(BuildContext context) {
    final l10n = MaterialLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final highlight = context.profileHighlight;
    final columnCount = widget.columns.length;
    return Dialog(
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 36, vertical: 24),
      backgroundColor: scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AlmanacRadius.sheet),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.45)),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: columnCount >= 3 ? 360 : 300),
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.enter): _submit,
            const SingleActivator(LogicalKeyboardKey.numpadEnter): _submit,
            const SingleActivator(LogicalKeyboardKey.escape): () {
              Navigator.of(context).pop();
            },
          },
          child: Focus(
            autofocus: true,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.title != null) ...[
                    Text(
                      widget.title!,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        letterSpacing: 0.2,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: AlmanacSpacing.sm),
                  ],
                  if (widget.columns.any(
                    (column) => column.label.trim().isNotEmpty,
                  )) ...[
                    Row(
                      children: [
                        for (var i = 0; i < columnCount; i++) ...[
                          if (widget.colonBetween && i == 1) _colonSpacer(),
                          Expanded(
                            child: Text(
                              widget.columns[i].label,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                    letterSpacing: 0.6,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: AlmanacSpacing.xxs),
                  ],
                  SizedBox(
                    height: _wheelHeight,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: scheme.surface,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: highlight.accentEnd,
                                width: 1.4,
                              ),
                            ),
                            child: const SizedBox(
                              height: _itemExtent,
                              width: double.infinity,
                            ),
                          ),
                        ),
                        ShaderMask(
                          shaderCallback: (rect) {
                            return const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color(0x00FFFFFF),
                                Color(0xFFFFFFFF),
                                Color(0xFFFFFFFF),
                                Color(0x00FFFFFF),
                              ],
                              stops: [0, 0.18, 0.82, 1],
                            ).createShader(rect);
                          },
                          blendMode: BlendMode.dstIn,
                          child: Row(
                            children: [
                              for (var i = 0; i < columnCount; i++) ...[
                                if (widget.colonBetween && i == 1)
                                  _colon(scheme),
                                Expanded(child: _wheel(i, scheme)),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 2, 4, 2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text(l10n.cancelButtonLabel),
                        ),
                        TextButton(
                          onPressed: _submit,
                          child: Text(l10n.okButtonLabel),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _wheel(int index, ColorScheme scheme) {
    final column = widget.columns[index];
    return CupertinoTheme(
      data: CupertinoThemeData(
        brightness: Theme.of(context).brightness,
        textTheme: CupertinoTextThemeData(
          pickerTextStyle: TextStyle(
            color: scheme.onSurface,
            fontSize: 26,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
      child: CupertinoPicker(
        scrollController: _controllers[index],
        itemExtent: _itemExtent,
        looping: column.looping,
        magnification: 1.0,
        squeeze: 1.12,
        useMagnifier: false,
        selectionOverlay: const CupertinoPickerDefaultSelectionOverlay(
          background: Color(0x00000000),
          capStartEdge: false,
          capEndEdge: false,
        ),
        onSelectedItemChanged: (value) {
          HapticFeedback.selectionClick();
          _selected[index] = value;
        },
        children: [
          for (var item = 0; item < column.itemCount; item++)
            Center(child: Text(item.toString().padLeft(column.padDigits, '0'))),
        ],
      ),
    );
  }
}
