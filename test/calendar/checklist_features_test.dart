import 'package:almanac/calendar/calendar_types.dart';
import 'package:almanac/calendar/widgets/forms/checklist_tree.dart';
import 'package:almanac/data/local/checklist_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('codec round-trips quantity', () {
    const items = [
      ChecklistItem(id: 'squat', title: 'Приседания', quantity: 40),
      ChecklistItem(id: 'buy', title: 'Молоко'),
    ];
    final restored = ChecklistCodec.decode(ChecklistCodec.encode(items));
    expect(restored.first.quantity, 40);
    expect(restored.last.quantity, isNull);
  });

  test('reorder moves siblings on the same level only', () {
    const items = [
      ChecklistItem(id: 'a', title: 'A'),
      ChecklistItem(
        id: 'b',
        title: 'B',
        children: [
          ChecklistItem(id: 'b1', title: 'B1'),
          ChecklistItem(id: 'b2', title: 'B2'),
        ],
      ),
      ChecklistItem(id: 'c', title: 'C'),
    ];

    final roots = reorderChecklistSiblings(
      items: items,
      oldIndex: 0,
      newIndex: 2,
    );
    expect(roots.map((item) => item.id), ['b', 'a', 'c']);
    expect(roots[0].children.map((item) => item.id), ['b1', 'b2']);

    final nested = reorderChecklistSiblings(
      items: items,
      parentId: 'b',
      oldIndex: 0,
      newIndex: 2,
    );
    expect(nested.map((item) => item.id), ['a', 'b', 'c']);
    expect(nested[1].children.map((item) => item.id), ['b2', 'b1']);
  });
}
