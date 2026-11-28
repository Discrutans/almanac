import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/almanac_tokens.dart';
import '../../../core/ui/almanac_dialogs.dart';
import '../../../core/ui/almanac_wheel_picker.dart';
import '../../calendar_types.dart';
import 'checklist_tree.dart';

enum ChecklistViewMode { view, edit }

/// Единый вид чек-листа: открытые пункты яркие, выполненные — dim.
class ChecklistView extends StatefulWidget {
  const ChecklistView({
    super.key,
    required this.items,
    required this.onChanged,
    this.mode = ChecklistViewMode.view,
    this.showProgress = true,
    this.compact = false,
    this.progressColor,
    this.showComposer = true,
  });

  final List<ChecklistItem> items;
  final ValueChanged<List<ChecklistItem>>? onChanged;
  final ChecklistViewMode mode;
  final bool showProgress;
  final bool compact;
  final Color? progressColor;
  final bool showComposer;

  static const deleteDropKey = ValueKey<String>('checklist-delete-drop');

  @override
  State<ChecklistView> createState() => ChecklistViewState();
}

class ChecklistViewState extends State<ChecklistView> {
  static const _collapseCompletedAt = 5;
  static const _maxVisibleDepth = 3;
  static const _dimOpacity = 0.42;
  static const _maxQuantity = 200;

  final _newTaskController = TextEditingController();
  final _controllers = <String, TextEditingController>{};
  final _focusNodes = <String, FocusNode>{};
  final _dropZoneKey = GlobalKey();
  var _showCompleted = false;
  String? _focusItemId;
  String? _draggingItemId;
  var _dropOnDelete = false;
  var _dragPointerBound = false;
  Offset? _lastDragGlobal;

  @override
  void dispose() {
    _unbindDragPointer();
    _newTaskController.dispose();
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  FocusNode _focusNodeFor(String id) => _focusNodes.putIfAbsent(
    id,
    () => FocusNode(debugLabel: 'checklist-item-$id'),
  );

  void _scheduleItemFocus(String id, {int attempt = 0}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _focusItemId != id) return;
      final node = _focusNodes[id];
      final primary = FocusManager.instance.primaryFocus;
      if (node == null || node.context == null) {
        if (attempt < 8) _scheduleItemFocus(id, attempt: attempt + 1);
        return;
      }
      if (node.hasFocus) {
        final controller = _controllers[id];
        if (controller != null) {
          controller.selection = TextSelection.collapsed(
            offset: controller.text.length,
          );
        }
        SystemChannels.textInput.invokeMethod<void>('TextInput.show');
        _focusItemId = null;
        return;
      }
      if (primary != null && primary != node && primary is! FocusScopeNode) {
        primary.unfocus();
      }
      node.requestFocus();
      if (attempt < 8) {
        _scheduleItemFocus(id, attempt: attempt + 1);
      }
    });
  }

  void commitPendingDraft() => _addRootItem();

  int get _completedCount =>
      widget.items.fold<int>(0, (sum, item) => sum + item.completedCount);

  int get _totalCount =>
      widget.items.fold<int>(0, (sum, item) => sum + item.totalCount);

  bool get _isDragging => _draggingItemId != null;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final entries = flattenChecklistTree(widget.items);
    final hideCompleted =
        _completedCount >= _collapseCompletedAt && !_showCompleted;
    final visible = [
      for (final entry in entries)
        if (entry.depth < _maxVisibleDepth &&
            !(hideCompleted && _branchFullyDone(entry.item)))
          entry,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showProgress && _totalCount > 0) ...[
          CompactChecklistProgress(
            completed: _completedCount,
            total: _totalCount,
            color: widget.progressColor ?? scheme.primary,
            label: l10n.checklistsProgress(_completedCount, _totalCount),
          ),
          const SizedBox(height: AlmanacSpacing.xs),
        ],
        if (widget.mode == ChecklistViewMode.edit)
          _editLevel(
            context: context,
            items: widget.items,
            depth: 0,
            parentId: null,
            l10n: l10n,
            scheme: scheme,
            hideCompleted: hideCompleted,
          )
        else
          for (final entry in visible) _itemRow(context, entry, l10n, scheme),
        if (_completedCount >= _collapseCompletedAt)
          TextButton(
            onPressed: () => setState(() => _showCompleted = !_showCompleted),
            child: Text(
              _showCompleted
                  ? l10n.checklistHideCompleted
                  : l10n.checklistCompletedSection(_completedCount),
            ),
          ),
        if (widget.mode == ChecklistViewMode.edit &&
            (widget.showComposer || _isDragging))
          _composerOrDeleteSlot(l10n, scheme),
      ],
    );
  }

  Widget _editLevel({
    required BuildContext context,
    required List<ChecklistItem> items,
    required int depth,
    required String? parentId,
    required AppLocalizations l10n,
    required ColorScheme scheme,
    required bool hideCompleted,
  }) {
    final visible = [
      for (final item in items)
        if (!(hideCompleted && _branchFullyDone(item))) item,
    ];
    if (visible.isEmpty) return const SizedBox.shrink();
    return ReorderableListView.builder(
      shrinkWrap: true,
      primary: false,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      itemCount: visible.length,
      onReorderStart: (index) {
        if (index >= 0 && index < visible.length) {
          _beginDrag(visible[index].id);
        }
      },
      onReorderEnd: (_) => _finishDrag(),
      onReorder: (oldIndex, newIndex) {
        if (_willDeleteDrag()) return;
        _emit(
          reorderChecklistSiblings(
            items: widget.items,
            parentId: parentId,
            oldIndex: oldIndex,
            newIndex: newIndex,
            isHidden: hideCompleted ? _branchFullyDone : null,
          ),
        );
      },
      proxyDecorator: (child, index, animation) {
        return Material(
          color: scheme.surface,
          elevation: 3,
          shadowColor: scheme.shadow.withValues(alpha: 0.18),
          borderRadius: AlmanacRadius.control,
          child: child,
        );
      },
      itemBuilder: (context, index) {
        final item = visible[index];
        return KeyedSubtree(
          key: ValueKey(item.id),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _itemRow(
                context,
                ChecklistTreeEntry(
                  item: item,
                  depth: depth,
                  isLast: index == visible.length - 1,
                  ancestorContinues: const [],
                ),
                l10n,
                scheme,
                dragIndex: index,
              ),
              if (item.children.isNotEmpty && depth + 1 < _maxVisibleDepth)
                _editLevel(
                  context: context,
                  items: item.children,
                  depth: depth + 1,
                  parentId: item.id,
                  l10n: l10n,
                  scheme: scheme,
                  hideCompleted: hideCompleted,
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _itemRow(
    BuildContext context,
    ChecklistTreeEntry entry,
    AppLocalizations l10n,
    ColorScheme scheme, {
    int? dragIndex,
  }) {
    final item = entry.item;
    final completed = item.completed;
    final canAddSubtask =
        widget.mode == ChecklistViewMode.edit &&
        !completed &&
        entry.depth + 1 < _maxVisibleDepth;
    final focusNode = widget.mode == ChecklistViewMode.edit && !completed
        ? _focusNodeFor(item.id)
        : null;

    final actions = <Widget>[
      _quantityControl(context, item, l10n, scheme),
      if (canAddSubtask)
        _iconAction(
          tooltip: l10n.checklistSubtaskTooltip,
          onTap: () => _addSubtask(item.id),
          icon: const _SubtaskAddIcon(),
        ),
      if (widget.mode == ChecklistViewMode.edit && dragIndex != null)
        ReorderableDragStartListener(
          index: dragIndex,
          child: Tooltip(
            message: l10n.checklistDragTooltip,
            child: const SizedBox(
              width: AlmanacSizes.iconButton,
              height: AlmanacSizes.iconButton,
              child: Icon(Icons.drag_handle_rounded, size: 20),
            ),
          ),
        ),
    ];

    final content = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _RoundCheckbox(
          completed: completed,
          onChanged: widget.onChanged == null ? null : () => _toggle(item.id),
          semanticLabel: completed
              ? l10n.checklistItemCompleted
              : l10n.checklistItemOpen,
        ),
        const SizedBox(width: AlmanacSpacing.xs),
        Expanded(child: _titleWidget(context, entry, l10n, scheme)),
        ...actions,
      ],
    );

    final highlight = focusNode == null
        ? null
        : ListenableBuilder(
            listenable: focusNode,
            builder: (context, _) {
              final focused = focusNode.hasFocus || _focusItemId == item.id;
              if (!focused) return const SizedBox.shrink();
              return DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.10),
                  borderRadius: AlmanacRadius.control,
                  border: Border.all(color: scheme.primary, width: 1.5),
                ),
              );
            },
          );

    final row = Padding(
      padding: EdgeInsets.only(
        left: entry.depth * 32,
        bottom: AlmanacSpacing.xxs,
      ),
      child: Stack(
        children: [
          if (highlight != null) Positioned.fill(child: highlight),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AlmanacSpacing.xxs),
            child: content,
          ),
        ],
      ),
    );

    return AnimatedOpacity(
      duration: AlmanacDurations.fast,
      opacity: completed ? _dimOpacity : 1,
      child: row,
    );
  }

  Widget _titleWidget(
    BuildContext context,
    ChecklistTreeEntry entry,
    AppLocalizations l10n,
    ColorScheme scheme,
  ) {
    final item = entry.item;
    final style = Theme.of(context).textTheme.bodyMedium?.copyWith(
      color: item.completed ? scheme.onSurfaceVariant : scheme.onSurface,
      decoration: item.completed ? TextDecoration.lineThrough : null,
      decorationThickness: item.completed ? 1 : null,
      decorationColor: scheme.outline.withValues(alpha: 0.45),
    );

    if (widget.mode == ChecklistViewMode.view || item.completed) {
      return Text(
        item.title,
        maxLines: widget.compact ? 1 : 2,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }

    final controller = _controllers.putIfAbsent(
      item.id,
      () => TextEditingController(text: item.title),
    );
    if (controller.text != item.title) {
      controller.value = controller.value.copyWith(
        text: item.title,
        selection: TextSelection.collapsed(offset: item.title.length),
      );
    }
    final focusNode = _focusNodeFor(item.id);
    final shouldFocus = _focusItemId == item.id;
    final field = Theme(
      data: Theme.of(context).copyWith(
        textSelectionTheme: TextSelectionThemeData(
          cursorColor: scheme.primary,
          selectionColor: scheme.primary.withValues(alpha: 0.35),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          filled: false,
          isDense: true,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
        ),
      ),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        autofocus: shouldFocus,
        showCursor: true,
        cursorWidth: 2.5,
        cursorColor: scheme.primary,
        cursorOpacityAnimates: false,
        enableInteractiveSelection: true,
        maxLines: 1,
        strutStyle: const StrutStyle(forceStrutHeight: true, height: 1.3),
        style: style,
        decoration: const InputDecoration(
          isDense: true,
          filled: false,
          fillColor: Colors.transparent,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(vertical: 10),
        ),
        onChanged: (value) => _updateTitle(item.id, value),
      ),
    );

    return Stack(
      alignment: Alignment.centerLeft,
      children: [
        field,
        ListenableBuilder(
          listenable: Listenable.merge([focusNode, controller]),
          builder: (context, _) {
            final showCaret =
                (focusNode.hasFocus || shouldFocus) && controller.text.isEmpty;
            if (!showCaret) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(left: 1),
              child: _BlinkingCaret(color: scheme.primary),
            );
          },
        ),
      ],
    );
  }

  void _emit(List<ChecklistItem> items) {
    widget.onChanged?.call(items);
  }

  void _toggle(String id) {
    if (widget.onChanged == null) return;
    HapticFeedback.selectionClick();
    _emit(
      _replace(widget.items, id, (item) {
        return item.copyWith(completed: !item.completed);
      }),
    );
  }

  void _updateTitle(String id, String title) {
    _emit(_replace(widget.items, id, (item) => item.copyWith(title: title)));
  }

  Widget _quantityControl(
    BuildContext context,
    ChecklistItem item,
    AppLocalizations l10n,
    ColorScheme scheme,
  ) {
    final quantity = item.quantity;
    final showValue = quantity != null && quantity > 0;
    final canEdit = widget.onChanged != null;
    if (!canEdit && !showValue) {
      return const SizedBox.shrink();
    }
    final number = showValue
        ? Padding(
            padding: const EdgeInsets.only(right: AlmanacSpacing.xxs),
            child: Text(
              '× $quantity',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
                letterSpacing: -0.3,
              ),
            ),
          )
        : null;
    if (!canEdit) {
      return number ?? const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(left: AlmanacSpacing.xxs),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ?number,
          _iconAction(
            key: ValueKey('checklist-qty-${item.id}'),
            tooltip: l10n.checklistQuantityTooltip,
            onTap: () => _pickQuantity(context, item, l10n),
            icon: const Icon(Icons.dialpad_outlined, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _iconAction({
    Key? key,
    required String tooltip,
    required VoidCallback onTap,
    required Widget icon,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        key: key,
        canRequestFocus: false,
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: IconTheme.merge(
            data: const IconThemeData(size: 18),
            child: icon,
          ),
        ),
      ),
    );
  }

  Future<void> _pickQuantity(
    BuildContext context,
    ChecklistItem item,
    AppLocalizations l10n,
  ) async {
    final selected = (item.quantity ?? 0).clamp(0, _maxQuantity);
    final picked = await showAlmanacDialog<List<int>>(
      context: context,
      transitionDuration: Duration.zero,
      builder: (_) => AlmanacWheelPickerDialog(
        title: l10n.checklistQuantityTitle,
        columns: [
          AlmanacWheelPickerColumn(
            itemCount: _maxQuantity + 1,
            selected: selected,
            label: '',
            looping: false,
            padDigits: 0,
          ),
        ],
      ),
    );
    if (!mounted || picked == null || picked.isEmpty) return;
    final value = picked.first;
    _setQuantity(item.id, value <= 0 ? null : value);
  }

  void _setQuantity(String id, int? quantity) {
    _emit(
      _replace(widget.items, id, (item) {
        return item.copyWith(
          quantity: quantity,
          clearQuantity: quantity == null,
        );
      }),
    );
  }

  Widget _composerOrDeleteSlot(AppLocalizations l10n, ColorScheme scheme) {
    return KeyedSubtree(
      key: _dropZoneKey,
      child: AnimatedSwitcher(
        duration: AlmanacDurations.fast,
        child: _isDragging
            ? _ChecklistDeleteDropZone(
                key: ChecklistView.deleteDropKey,
                armed: _dropOnDelete,
                label: l10n.checklistDropToDelete,
              )
            : ChecklistComposer(
                controller: _newTaskController,
                onSubmit: _addRootItem,
              ),
      ),
    );
  }

  void _beginDrag(String id) {
    _draggingItemId = id;
    _dropOnDelete = false;
    if (!_dragPointerBound) {
      GestureBinding.instance.pointerRouter.addGlobalRoute(_handleDragPointer);
      _dragPointerBound = true;
    }
    setState(() {});
  }

  void _handleDragPointer(PointerEvent event) {
    if (event is! PointerMoveEvent && event is! PointerUpEvent) return;
    _lastDragGlobal = event.position;
    final over = _hitTestDropZone(event.position);
    if (over == _dropOnDelete) return;
    _dropOnDelete = over;
    if (over) HapticFeedback.selectionClick();
    if (mounted) setState(() {});
  }

  bool _hitTestDropZone(Offset global) {
    final box = _dropZoneKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return false;
    final local = box.globalToLocal(global);
    return (Offset.zero & box.size).inflate(12).contains(local);
  }

  bool _willDeleteDrag() {
    if (_draggingItemId == null) return false;
    if (_dropOnDelete) return true;
    final pos = _lastDragGlobal;
    return pos != null && _hitTestDropZone(pos);
  }

  void _unbindDragPointer() {
    if (!_dragPointerBound) return;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_handleDragPointer);
    _dragPointerBound = false;
  }

  void _finishDrag() {
    final id = _draggingItemId;
    final shouldDelete = _willDeleteDrag();
    _unbindDragPointer();
    _draggingItemId = null;
    _dropOnDelete = false;
    _lastDragGlobal = null;
    if (shouldDelete && id != null) {
      HapticFeedback.mediumImpact();
      _delete(id);
      return;
    }
    if (mounted) setState(() {});
  }

  void _addRootItem() {
    final title = _newTaskController.text.trim();
    if (title.isEmpty) return;
    _newTaskController.clear();
    _emit([...widget.items, ChecklistItem(id: _newId(), title: title)]);
  }

  void _addSubtask(String parentId) {
    final id = _newId();
    _focusItemId = id;
    _emit(
      _replace(widget.items, parentId, (item) {
        return item.copyWith(
          children: [
            ...item.children,
            ChecklistItem(id: id, title: ''),
          ],
        );
      }),
    );
    _scheduleItemFocus(id);
  }

  void _delete(String id) {
    _controllers.remove(id)?.dispose();
    _focusNodes.remove(id)?.dispose();
    _emit(_removeItem(widget.items, id));
  }

  List<ChecklistItem> _replace(
    List<ChecklistItem> items,
    String id,
    ChecklistItem Function(ChecklistItem item) update,
  ) {
    return [
      for (final item in items)
        if (item.id == id)
          update(item)
        else
          item.copyWith(children: _replace(item.children, id, update)),
    ];
  }

  List<ChecklistItem> _removeItem(List<ChecklistItem> items, String id) {
    return [
      for (final item in items)
        if (item.id != id)
          item.copyWith(children: _removeItem(item.children, id)),
    ];
  }

  bool _branchFullyDone(ChecklistItem item) =>
      item.totalCount > 0 && item.completedCount == item.totalCount;

  String _newId() => 'checklist-${DateTime.now().microsecondsSinceEpoch}';
}

/// Поле новой задачи: выглядит как пустая строка чек-листа и стоит под пунктами.
class ChecklistComposer extends StatelessWidget {
  const ChecklistComposer({
    super.key,
    required this.controller,
    required this.onSubmit,
  });

  static const composerKey = ValueKey<String>('checklist-composer');

  final TextEditingController controller;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Row(
      key: composerKey,
      children: [
        SizedBox(
          width: AlmanacSizes.iconButton,
          height: AlmanacSizes.iconButton,
          child: Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: scheme.outline, width: 1.5),
              ),
              child: const SizedBox(width: 24, height: 24),
            ),
          ),
        ),
        const SizedBox(width: AlmanacSpacing.xs),
        Expanded(
          child: TextField(
            controller: controller,
            maxLines: 1,
            textInputAction: TextInputAction.done,
            style: Theme.of(context).textTheme.bodyMedium,
            decoration: InputDecoration(
              hintText: l10n.checklistNewTask,
              isDense: true,
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
            ),
            onSubmitted: (_) => onSubmit(),
          ),
        ),
        const SizedBox(width: AlmanacSpacing.xxs),
        SizedBox(
          width: AlmanacSizes.iconButton,
          height: AlmanacSizes.iconButton,
          child: IconButton(
            onPressed: onSubmit,
            tooltip: l10n.checklistAddTaskTooltip,
            icon: const Icon(Icons.add, size: 20),
          ),
        ),
      ],
    );
  }
}

class _ChecklistDeleteDropZone extends StatelessWidget {
  const _ChecklistDeleteDropZone({
    super.key,
    required this.armed,
    required this.label,
  });

  final bool armed;
  final String label;

  @override
  Widget build(BuildContext context) {
    final danger = context.almanacColors.danger;
    final onDanger = AlmanacBrand.onFill(danger);
    return Tooltip(
      message: label,
      child: AnimatedContainer(
        duration: AlmanacDurations.fast,
        height: AlmanacSizes.buttonHeight,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: danger.withValues(alpha: armed ? 1 : 0.82),
          borderRadius: AlmanacRadius.card,
        ),
        child: Icon(Icons.delete_outline_rounded, color: onDanger, size: 22),
      ),
    );
  }
}

class _SubtaskAddIcon extends StatelessWidget {
  const _SubtaskAddIcon();

  @override
  Widget build(BuildContext context) {
    final color =
        IconTheme.of(context).color ?? Theme.of(context).colorScheme.onSurface;
    return SizedBox(
      width: 18,
      height: 18,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(Icons.subdirectory_arrow_right_rounded, size: 16, color: color),
          Positioned(
            right: -4,
            top: -4,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.add, size: 11, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class _BlinkingCaret extends StatefulWidget {
  const _BlinkingCaret({required this.color});

  final Color color;

  @override
  State<_BlinkingCaret> createState() => _BlinkingCaretState();
}

class _BlinkingCaretState extends State<_BlinkingCaret>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 530),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _controller,
      child: IgnorePointer(
        child: Container(width: 2, height: 18, color: widget.color),
      ),
    );
  }
}

class _RoundCheckbox extends StatelessWidget {
  const _RoundCheckbox({
    required this.completed,
    required this.onChanged,
    required this.semanticLabel,
  });

  final bool completed;
  final VoidCallback? onChanged;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      checked: completed,
      enabled: onChanged != null,
      label: semanticLabel,
      child: InkWell(
        onTap: onChanged,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: AlmanacSizes.iconButton,
          height: AlmanacSizes.iconButton,
          child: Center(
            child: AnimatedContainer(
              duration: AlmanacDurations.fast,
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: completed
                    ? scheme.outlineVariant.withValues(alpha: 0.2)
                    : Colors.transparent,
                border: Border.all(
                  color: completed ? scheme.outline : scheme.outline,
                  width: 1.5,
                ),
              ),
              child: completed
                  ? Icon(
                      Icons.check_rounded,
                      size: 16,
                      color: scheme.onSurfaceVariant,
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
