import 'dart:async';

import 'package:flutter/material.dart';

import '../core/localization/app_localizations.dart';
import '../core/theme/almanac_tokens.dart';
import '../core/ui/almanac_card.dart';
import 'onboarding_keys.dart';
import 'onboarding_slides.dart';

/// Подсказка поверх настоящего календаря: спотлайт, жест, подпись.
class OnboardingCoachOverlay extends StatefulWidget {
  const OnboardingCoachOverlay({
    super.key,
    required this.slide,
    required this.index,
    required this.count,
    required this.chromeKey,
    required this.onSkip,
    required this.onNext,
  });

  final OnboardingSlide slide;
  final int index;
  final int count;
  final GlobalKey chromeKey;
  final VoidCallback onSkip;
  final VoidCallback onNext;

  @override
  State<OnboardingCoachOverlay> createState() => _OnboardingCoachOverlayState();
}

class _OnboardingCoachOverlayState extends State<OnboardingCoachOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion;
  Rect? _hole;
  var _measureAttempts = 0;

  bool get _isWidgetTest {
    return WidgetsBinding.instance.runtimeType.toString().contains(
      'TestWidgetsFlutterBinding',
    );
  }

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    if (_isWidgetTest) {
      _motion.value = 0.42;
    } else {
      unawaited(_motion.repeat());
    }
    _scheduleMeasure();
  }

  @override
  void didUpdateWidget(covariant OnboardingCoachOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      if (!_isWidgetTest) {
        _motion
          ..reset()
          ..repeat();
      }
      _hole = null;
      _scheduleMeasure();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  void _scheduleMeasure() {
    _measureAttempts = 0;
    _tryMeasure();
  }

  void _tryMeasure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final hole = _resolveHole();
      if (hole != null) {
        setState(() => _hole = hole);
        return;
      }
      if (_measureAttempts < 6) {
        _measureAttempts += 1;
        _tryMeasure();
        return;
      }
      setState(() => _hole = null);
    });
  }

  Rect? _resolveHole() {
    final overlayBox = context.findRenderObject() as RenderBox?;
    if (overlayBox == null || !overlayBox.hasSize) return null;
    for (final key in [widget.slide.targetKey, ...widget.slide.fallbackKeys]) {
      final box = _boxForKey(key);
      if (box == null || !box.hasSize) continue;
      if (box.size.width < 8 || box.size.height < 8) continue;
      final origin = overlayBox.globalToLocal(box.localToGlobal(Offset.zero));
      var hole = origin & box.size;
      if (widget.slide.tightenSpotlight) {
        hole = _tightenHole(hole);
      }
      return hole;
    }
    return null;
  }

  Rect _tightenHole(Rect hole) {
    if (hole.height <= 200) return hole;
    const height = 176.0;
    final top = hole.top + (hole.height - height) * 0.28;
    return Rect.fromLTWH(
      hole.left + 10,
      top,
      (hole.width - 20).clamp(48.0, hole.width),
      height,
    );
  }

  RenderBox? _boxForKey(Key key) {
    final root = widget.chromeKey.currentContext;
    if (root == null) return null;
    RenderBox? box;
    void visit(Element element) {
      if (box != null) return;
      if (element.widget.key == key) {
        final render = element.renderObject;
        if (render is RenderBox && render.hasSize) {
          box = render;
          return;
        }
      }
      element.visitChildren(visit);
    }

    if (root is Element) {
      visit(root);
    } else {
      root.visitChildElements(visit);
    }
    return box;
  }

  String _gestureLabel(AppLocalizations l10n) {
    return switch (widget.slide.motion) {
      OnboardingMotion.none => '',
      OnboardingMotion.tap => l10n.onboardingGestureTap,
      OnboardingMotion.drag => l10n.onboardingGestureHold,
      OnboardingMotion.swipe => l10n.onboardingGestureSwipe,
    };
  }

  IconData _gestureIcon() {
    return switch (widget.slide.motion) {
      OnboardingMotion.none => Icons.touch_app_outlined,
      OnboardingMotion.tap => Icons.touch_app_outlined,
      OnboardingMotion.drag => Icons.pan_tool_alt_outlined,
      OnboardingMotion.swipe => Icons.swipe_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final accent = context.profileHighlight.accentEnd;
    final atEnd = widget.index >= widget.count - 1;
    final hole = _hole;
    final captionAtBottom = hole == null || hole.center.dy < 300;

    return KeyedSubtree(
      key: OnboardingKeys.overlay,
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedBuilder(
          animation: _motion,
          builder: (context, _) {
            final t = _motion.value;
            return Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _SpotlightPainter(
                      hole: hole,
                      scrim: scheme.scrim.withValues(alpha: 0.58),
                      accent: accent,
                      pulse: t,
                    ),
                  ),
                ),
                const Positioned.fill(child: AbsorbPointer()),
                if (widget.slide.motion == OnboardingMotion.drag &&
                    hole != null)
                  _MovingEventChip(hole: hole, t: t, color: accent),
                if (widget.slide.motion != OnboardingMotion.none &&
                    hole != null)
                  _GhostFinger(
                    hole: hole,
                    t: t,
                    motion: widget.slide.motion,
                    color: accent,
                  ),
                Align(
                  alignment: captionAtBottom
                      ? Alignment.bottomCenter
                      : Alignment.topCenter,
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AlmanacSpacing.sm,
                        AlmanacSpacing.sm,
                        AlmanacSpacing.sm,
                        AlmanacSpacing.sm,
                      ),
                      child: AlmanacCard(
                        elevated: true,
                        padding: const EdgeInsets.fromLTRB(
                          AlmanacSpacing.md,
                          AlmanacSpacing.sm,
                          AlmanacSpacing.md,
                          AlmanacSpacing.sm,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              l10n.onboardingStepOf(
                                widget.index + 1,
                                widget.count,
                              ),
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                            const SizedBox(height: AlmanacSpacing.xxs),
                            Text(
                              widget.slide.title,
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: AlmanacSpacing.xxs),
                            Text(
                              widget.slide.body,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            if (widget.slide.motion != OnboardingMotion.none)
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: AlmanacSpacing.sm,
                                ),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: _GestureChip(
                                    icon: _gestureIcon(),
                                    label: _gestureLabel(l10n),
                                    color: accent,
                                  ),
                                ),
                              ),
                            const SizedBox(height: AlmanacSpacing.sm),
                            Row(
                              children: [
                                Flexible(
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: TextButton(
                                      key: OnboardingKeys.skip,
                                      style: TextButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                      ),
                                      onPressed: widget.onSkip,
                                      child: Text(l10n.onboardingSkip),
                                    ),
                                  ),
                                ),
                                FilledButton(
                                  key: atEnd
                                      ? OnboardingKeys.done
                                      : OnboardingKeys.next,
                                  style: FilledButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    minimumSize: const Size(72, 40),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: widget.onNext,
                                  child: Text(
                                    atEnd ? l10n.done : l10n.onboardingNext,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _GestureChip extends StatelessWidget {
  const _GestureChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: AlmanacRadius.pill,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  const _SpotlightPainter({
    required this.hole,
    required this.scrim,
    required this.accent,
    required this.pulse,
  });

  final Rect? hole;
  final Color scrim;
  final Color accent;
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final overlay = Path()..addRect(Offset.zero & size);
    final target = hole?.inflate(10);
    if (target != null) {
      final radius = Radius.circular(AlmanacRadius.md);
      final cut = Path()..addRRect(RRect.fromRectAndRadius(target, radius));
      canvas.drawPath(
        Path.combine(PathOperation.difference, overlay, cut),
        Paint()..color = scrim,
      );
      final glow = (0.35 + (1 - (pulse - 0.5).abs() * 2).clamp(0.0, 1.0) * 0.4);
      canvas.drawRRect(
        RRect.fromRectAndRadius(target.inflate(3), radius),
        Paint()
          ..color = accent.withValues(alpha: 0.18 * glow)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(target, radius),
        Paint()
          ..color = accent.withValues(alpha: 0.95)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
      return;
    }
    canvas.drawRect(Offset.zero & size, Paint()..color = scrim);
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter oldDelegate) {
    return oldDelegate.hole != hole ||
        oldDelegate.scrim != scrim ||
        oldDelegate.accent != accent ||
        oldDelegate.pulse != pulse;
  }
}

class _GhostFinger extends StatelessWidget {
  const _GhostFinger({
    required this.hole,
    required this.t,
    required this.motion,
    required this.color,
  });

  final Rect hole;
  final double t;
  final OnboardingMotion motion;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final curved = Curves.easeInOut.transform(t);
    final Offset center;
    var pulse = 0.0;
    switch (motion) {
      case OnboardingMotion.none:
        center = hole.center;
      case OnboardingMotion.tap:
        center = hole.center;
        pulse = curved;
      case OnboardingMotion.drag:
        center = Offset(
          hole.left + 36 + curved * (hole.width - 96).clamp(28, hole.width),
          hole.top + hole.height * 0.42,
        );
      case OnboardingMotion.swipe:
        center = Offset(
          hole.left + hole.width * (0.74 - curved * 0.46),
          hole.center.dy,
        );
    }
    return Positioned(
      left: center.dx - 22,
      top: center.dy - 22,
      child: IgnorePointer(
        child: SizedBox(
          width: 44,
          height: 44,
          child: Stack(
            alignment: Alignment.center,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: 0.16 + (1 - pulse) * 0.14),
                ),
                child: const SizedBox.expand(),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.92),
                    width: 1.6,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.38),
                      blurRadius: 10 + pulse * 12,
                    ),
                  ],
                ),
                child: SizedBox(
                  width: 28,
                  height: 28,
                  child: Center(
                    child: Icon(
                      motion == OnboardingMotion.swipe
                          ? Icons.swipe_outlined
                          : motion == OnboardingMotion.drag
                          ? Icons.pan_tool_alt
                          : Icons.touch_app,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MovingEventChip extends StatelessWidget {
  const _MovingEventChip({
    required this.hole,
    required this.t,
    required this.color,
  });

  final Rect hole;
  final double t;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final curved = Curves.easeInOut.transform(
      ((t - 0.1) * 1.18).clamp(0.0, 1.0),
    );
    final travel = (hole.width - 120).clamp(28.0, hole.width);
    final left = hole.left + 20 + curved * travel;
    final top = hole.top + hole.height * 0.28;
    return Positioned(
      left: left,
      top: top,
      width: 108,
      height: 40,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.88),
            borderRadius: AlmanacRadius.control,
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.28),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                Icon(
                  Icons.event_outlined,
                  size: 16,
                  color: AlmanacBrand.onFill(color),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '10:00–11:00',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: AlmanacBrand.onFill(color),
                      fontWeight: FontWeight.w600,
                    ),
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
