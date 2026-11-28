import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/almanac_tokens.dart';
import '../../../core/ui/almanac_fit_text.dart';
import '../../../core/ui/almanac_time_field.dart';
import '../../event_time_interval.dart';
import 'event_form_sections.dart';

class ExtraTimeWindowControllers {
  ExtraTimeWindowControllers({String start = '', String end = ''})
    : start = TextEditingController(text: start),
      end = TextEditingController(text: end);

  final TextEditingController start;
  final TextEditingController end;

  void dispose() {
    start.dispose();
    end.dispose();
  }
}

List<EventTimeInterval> extraIntervalsFromControllers(
  List<ExtraTimeWindowControllers> extras,
) {
  final result = <EventTimeInterval>[];
  for (final extra in extras) {
    final start = parseAlmanacTime(extra.start.text);
    final end = parseAlmanacTime(extra.end.text);
    if (start == null || end == null) continue;
    result.add(
      EventTimeInterval(
        startTime: formatAlmanacTime(start),
        endTime: formatAlmanacTime(end),
      ),
    );
  }
  return result;
}

class ExtraTimeWindowsEditor extends StatelessWidget {
  const ExtraTimeWindowsEditor({
    super.key,
    required this.extras,
    required this.onAdd,
    required this.onRemove,
    this.startLabel,
    this.endLabel,
    this.addLabel,
    this.maxCount,
    this.minCount = 0,
  });

  final List<ExtraTimeWindowControllers> extras;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;
  final String? startLabel;
  final String? endLabel;
  final String? addLabel;
  final int? maxCount;
  final int minCount;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final canAdd = maxCount == null || extras.length < maxCount!;
    final canRemove = extras.length > minCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < extras.length; i++) ...[
          const SizedBox(height: AlmanacSpacing.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: AlmanacTimeRangeFields(
                  startController: extras[i].start,
                  endController: extras[i].end,
                  startLabel: startLabel ?? l10n.startTime,
                  endLabel: endLabel ?? l10n.endTime,
                ),
              ),
              if (canRemove) ...[
                const SizedBox(width: AlmanacSpacing.xs),
                EventFormSideChip(
                  key: ValueKey('remove-time-window-$i'),
                  icon: Icons.close_rounded,
                  onTap: () => onRemove(i),
                ),
              ],
            ],
          ),
        ],
        if (canAdd) ...[
          const SizedBox(height: AlmanacSpacing.xs),
          Material(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
            borderRadius: AlmanacRadius.control,
            child: InkWell(
              key: const ValueKey('add-time-window'),
              onTap: onAdd,
              borderRadius: AlmanacRadius.control,
              child: SizedBox(
                height: AlmanacFieldLayout.height,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AlmanacSpacing.sm,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_rounded, color: scheme.onSurface),
                      const SizedBox(width: AlmanacSpacing.xs),
                      Flexible(
                        child: AlmanacFitText(
                          text: addLabel ?? l10n.addTimeWindow,
                          alignment: Alignment.center,
                          style:
                              Theme.of(context).textTheme.labelLarge?.copyWith(
                                color: scheme.onSurface,
                                fontWeight: FontWeight.w700,
                              ) ??
                              TextStyle(
                                color: scheme.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
