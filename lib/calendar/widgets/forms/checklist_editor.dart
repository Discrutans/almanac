import 'package:flutter/material.dart';
import '../../calendar_types.dart';
import 'checklist_view.dart';

/// Редактор чек-листа в форме создания/правки.
class ChecklistEditor extends StatefulWidget {
  const ChecklistEditor({
    super.key,
    required this.items,
    required this.onChanged,
    this.showComposer = true,
  });

  final List<ChecklistItem> items;
  final ValueChanged<List<ChecklistItem>> onChanged;
  final bool showComposer;

  @override
  ChecklistEditorState createState() => ChecklistEditorState();
}

class ChecklistEditorState extends State<ChecklistEditor> {
  final _viewKey = GlobalKey<ChecklistViewState>();

  void commitPendingDraft() {
    _viewKey.currentState?.commitPendingDraft();
  }

  @override
  Widget build(BuildContext context) {
    return ChecklistView(
      key: _viewKey,
      items: widget.items,
      onChanged: widget.onChanged,
      mode: ChecklistViewMode.edit,
      showComposer: widget.showComposer,
    );
  }
}
