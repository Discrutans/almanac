import 'package:flutter/material.dart';

import '../theme/almanac_tokens.dart';
import 'almanac_scroll.dart';

/// Форма с фиксированными кнопками для [showAlmanacSheet].
///
/// Оболочка панели поднимает [actions] (и опционально [pinned]) вниз,
/// а [body] оставляет в прокрутке. Клавиатура сдвигает весь столбец вверх.
class AlmanacFormPanel extends StatefulWidget {
  const AlmanacFormPanel({
    super.key,
    required this.body,
    this.actions,
    this.pinned,
  });

  final Widget body;
  final Widget? actions;
  final Widget? pinned;

  @override
  State<AlmanacFormPanel> createState() => _AlmanacFormPanelState();
}

class _AlmanacFormPanelState extends State<AlmanacFormPanel> {
  AlmanacSheetFormScope? _scope;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scope = AlmanacSheetFormScope.maybeOf(context);
    _publishChrome();
  }

  @override
  void didUpdateWidget(covariant AlmanacFormPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.actions, widget.actions) ||
        !identical(oldWidget.pinned, widget.pinned)) {
      _publishChrome();
    }
  }

  void _publishChrome() {
    final scope = _scope;
    if (scope == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!identical(scope.actions.value, widget.actions)) {
        scope.actions.value = widget.actions;
      }
      if (!identical(scope.pinned.value, widget.pinned)) {
        scope.pinned.value = widget.pinned;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_scope == null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          widget.body,
          if (widget.pinned != null) widget.pinned!,
          if (widget.actions != null) widget.actions!,
        ],
      );
    }
    return widget.body;
  }
}

/// Слот кнопок формы в оболочке панели.
class AlmanacSheetFormScope extends InheritedWidget {
  const AlmanacSheetFormScope({
    super.key,
    required this.actions,
    required this.pinned,
    required super.child,
  });

  final ValueNotifier<Widget?> actions;
  final ValueNotifier<Widget?> pinned;

  static AlmanacSheetFormScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AlmanacSheetFormScope>();
  }

  @override
  bool updateShouldNotify(AlmanacSheetFormScope oldWidget) {
    return actions != oldWidget.actions || pinned != oldWidget.pinned;
  }
}

/// Прокручиваемое тело панели; [pinned] и кнопки закреплены над клавиатурой.
class AlmanacSheetFormHost extends StatefulWidget {
  const AlmanacSheetFormHost({
    super.key,
    required this.child,
    required this.padding,
    required this.onScrollNotification,
    this.shrinkWrap = false,
    this.scrollable = true,
  });

  final Widget child;
  final EdgeInsets padding;
  final bool Function(ScrollNotification notification) onScrollNotification;
  final bool shrinkWrap;
  final bool scrollable;

  @override
  State<AlmanacSheetFormHost> createState() => _AlmanacSheetFormHostState();
}

class _AlmanacSheetFormHostState extends State<AlmanacSheetFormHost> {
  final _actions = ValueNotifier<Widget?>(null);
  final _pinned = ValueNotifier<Widget?>(null);
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    _actions.dispose();
    _pinned.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final body = widget.scrollable
        ? CustomScrollView(
            controller: _scrollController,
            primary: false,
            keyboardDismissBehavior: AlmanacScroll.keyboardDismiss,
            physics: AlmanacScroll.sheetPhysics(context),
            cacheExtent: AlmanacScroll.listCacheExtent,
            clipBehavior: Clip.hardEdge,
            shrinkWrap: widget.shrinkWrap,
            slivers: [
              SliverPadding(
                padding: widget.padding,
                sliver: SliverToBoxAdapter(child: widget.child),
              ),
            ],
          )
        : Padding(padding: widget.padding, child: widget.child);

    final scroller = NotificationListener<ScrollNotification>(
      onNotification: widget.onScrollNotification,
      child: body,
    );

    final chrome = AnimatedBuilder(
      animation: Listenable.merge([_actions, _pinned]),
      builder: (context, child) {
        final footer = _actions.value;
        final pinned = _pinned.value;
        if (footer == null && pinned == null) return child!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: child!),
            if (pinned != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AlmanacSpacing.md,
                  0,
                  AlmanacSpacing.md,
                  AlmanacSpacing.xs,
                ),
                child: pinned,
              ),
            if (footer != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AlmanacSpacing.md,
                  0,
                  AlmanacSpacing.md,
                  AlmanacSpacing.sm,
                ),
                child: footer,
              ),
          ],
        );
      },
      child: scroller,
    );

    // Hug-листы (меню «Что создать?») должны получать max-высоту от Flexible.
    // Обёртка Column+inset не сжимает shrinkWrap-скролл и даёт overflow.
    final hosted = widget.shrinkWrap
        ? chrome
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: chrome),
              const _AlmanacKeyboardInset(),
            ],
          );

    return AlmanacSheetFormScope(
      actions: _actions,
      pinned: _pinned,
      child: hosted,
    );
  }
}

/// Клавиатура двигает только этот отступ, без пересборки тела формы.
class _AlmanacKeyboardInset extends StatelessWidget {
  const _AlmanacKeyboardInset();

  @override
  Widget build(BuildContext context) {
    final keyboardBottom = MediaQuery.viewInsetsOf(context).bottom;
    if (keyboardBottom <= 0) return const SizedBox.shrink();
    return SizedBox(height: keyboardBottom);
  }
}
