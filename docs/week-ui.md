# Week UI — audit, architecture, spec

> Timed-перенос и preview: `WeekTimedDragLayer` + `WeekHoldMoveRecognizer` + `WeekMoveController`. Сверка: [project-guide §11](project-guide.md#11-актуальность-документации).

Недельный вид Almanac: **wide** (широкий экран) и **carousel** (узкий). Число видимых дней — **7 или 3** (`weekVisibleDays`).  
Визуальный язык: квадратные ячейки часа + `WeekEventCellContourPainter`.  
Документ закрывает фазы A–C плана week UI/UX.

## Audit (фаза A)

### Карта модулей

```
week_view.dart
  ├─ week_layout.dart          — compact vs carousel
  ├─ week_carousel_panel.dart  — обёртка WeekCarouselUnified
  ├─ week_carousel_sync.dart   — camera reveal / window shift / autoscroll
  └─ week_events_panel.dart    — WeekEventsDropGrid (wide)
widgets/week/
  ├─ week_session.dart          — camera → selection → slot → lock
  ├─ week_camera.dart           — dayIndex × columnWidth, 3↔7 remap
  ├─ week_carousel_unified.dart — sticky strip + one horizontal ScrollPosition
  ├─ week_events_drop_grid.dart — 3/7-col timed scroll + overlays
  ├─ week_day_column.dart       — tiles, slot, armed, preview, resize
  ├─ week_hour_grid.dart        — lines, labels, now-line
  ├─ week_hour_axis.dart        — segments, hideEmpty, pin helpers
  ├─ week_selection_frame.dart  — slot / armed / preview frame
  ├─ week_drag_policy.dart      — delays, lock, armed
  ├─ week_move_controller.dart  — start/update/commit preview
  ├─ week_drop_hit_test.dart    — drop targets, preview model
  └─ week_ui_tokens.dart        — shared opacities / scroll layer
```

### Дубли carousel ↔ wide (до унификации)

| Кусок | Carousel | Wide |
|-------|----------|------|
| Vertical timed scroll | `_timedScroll` (один) | `_timedScroll` |
| Labels overlay | Transform + bottom align | то же |
| Now-line | per-column `showNowLine` (default) | overlay, columns `showNowLine: false` |
| Pin apply | `weekAxisApplyPinPostFrame` | то же |
| Monolithic grid | да | да |
| Drop preview | `WeekSelectionFrame` primary | то же |
| Ghost lanes | opacity 0.38 | N/A (только выбранная неделя) |

### Gap-list (закрыто / остаток)

1. Now-line: единый overlay + `showNowLine: false` на колонках — закрыто.
2. Preview ≈ slot → разные alpha/border (`WeekUiTokens`) — закрыто; preview ≥ 0.15 для читаемости на hideEmpty Y-drag.
3. Magic numbers ghost/dragging → `WeekUiTokens` — закрыто.
4. Labels overlay → `WeekTimedScrollLayer` — закрыто.
5. Nested timed scroll vs long-press drag (primaryDelta spam, нет preview) — **закрыто:** `WeekTimedDragLayer`, hold-move recognizer, lock scroll при expand/drag + resize без primaryDelta.
6. hideEmpty expand → post-frame refresh drop target (carousel + wide) — закрыто.

## Architecture (фаза B)

### Общее

- `WeekHourAxis` — геометрия часа / hideEmpty.
- `WeekAxisViewportPin` + `weekAxisApplyPinPostFrame` — владение pin.
- `WeekUiTokens` + `WeekTimedScrollLayer` — визуал и scroll-sync overlays.
- `WeekDayColumn` — единый timed stack (z-order ниже).
- `WeekMoveController` — один preview/commit pipeline (carousel + wide).
- `WeekDragSession` / `week_drop_hit_test` — armed/lock policy и hit-test.

### Режим-специфично

- **Carousel:** `WeekSession` walks camera → selection → slot → lock. One `ScrollPosition`; sticky strip reads the same offset. 3- and 7-day snap one column (hour-label gutter on the left). 3↔7 remap keeps the left `dayIndex`. Slot never drives the camera and is dropped when its day leaves the frame. Empty tap opens the create sheet (30 min ghost); long-press resizes on the grid.
- **Wide:** колонки `Expanded` (3 или 7); now-line left = `index * colWidth`; удержание DnD у края сдвигает неделю (±7 дней).

### Z-order (оба режима)

`grid → emptyHit → allDayPad → tiles → now → dropPreview → armed → selectedSlot`  
(+ hour labels gutter overlay поверх viewport, IgnorePointer).

### Scroll ownership

- Carousel: один горизонтальный `ScrollPosition` (`controller`); полоска дат — overlay с тем же offset; вертикаль часов — `_timedScroll`.
- Wide timed: `_timedScroll`; no horizontal day scroll.
- Слот не сбрасывается на старте свайпа; исчезает, если его день ушёл из кадра.

### Жест карусели (3 / 7)

Палец ведёт ленту свободно; отпускание пружинит к ближайшей колонке дня (3 и 7). Свайп сдвигает левый день на +1, `selectedDate` не меняется; ◀ ▶ сдвигают камеру на день. Шапка — видимый диапазон от левой колонки. Empty tap: слот 1 час (без шторки); «Создать» открывает форму. Drag карточки: Overlay-lift 0.8 с диапазоном времени; autoscroll 48 px постоянной скоростью.

## Spec — каталог функций

| # | Функция | Carousel | Wide | Приёмка |
|---|---------|----------|------|---------|
| 1 | Select / snap / reveal / today | да | select only | Камера не прыгает, если день уже в кадре |
| 2 | Sticky strip | да | N/A (month/week chrome иначе) | Strip не уезжает с часами |
| 3 | Ghost days | нет | N/A | Лента сплошная; колонки равноправны |
| 4 | Monolithic grid | да | да | Без стыков колонок |
| 5 | Labels + live | да | да | Live только на labels |
| 6 | Now-line | overlay | overlay | Только сегодня, sync scroll |
| 7 | 24h axis + pin | да | да | Ось всегда полные сутки; pin при zoom/drag |
| 8 | Pinch zoom | да | да | Labels scale, pin держит минуты |
| 9 | Timed tiles + cascade | да | да | Contour = cell; пороги из tokens |
| 10 | All-day in pad | да | да | Не ломает timed hit-test |
| 11 | Empty → slot | да | да | 1 час; шторка только с кнопки «Создать» |
| 12 | Slot + handles | да | да | Сильнее preview |
| 13 | Resize event | да | да | Live labels, commit/cancel |
| 14 | Armed / lock | да | да | Delays из policy |
| 15 | Drag + preview | да | да | Overlay 0.8 + start–end; preview слабее slot |
| 16 | Slot drag | да | да | Тот же preview pipeline |
| 17 | Autoscroll | V+H + extend | V + week shift | Край 48 px, горизонталь постоянной скоростью |
| 18 | Overlap warn | да | да | Warn, не блок timed |
| 19 | Drag hint | — | — | Тур при первом запуске / Настройки → Подсказки |
| 20 | Color / foreign | да | да | Opacity/marker из profile visual |

### Состояния рамки

| Роль | fill α | border | handles |
|------|--------|--------|---------|
| Drop preview | `previewFillAlpha` | `previewBorderWidth` | нет |
| Armed | `armedFillAlpha` | `armedBorderWidth` | да |
| Selected slot | `slotFillAlpha` | `slotBorderWidth` | да |

### Токены

См. [`week_ui_tokens.dart`](../lib/calendar/widgets/week/week_ui_tokens.dart).
