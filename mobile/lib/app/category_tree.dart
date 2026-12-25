import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/category_layout.dart';
import '../data/database.dart';
import '../l10n/app_localizations.dart';
import 'category_names.dart';
import 'design_tokens.g.dart';

class CategoryTree extends StatefulWidget {
  const CategoryTree({
    required this.layout,
    required this.type,
    this.eligible,
    this.hidden,
    this.selectedId,
    this.onPick,
    this.onMove,
    super.key,
  });

  final CategoryLayout layout;
  final String type;
  final bool Function(CategoryRow)? eligible;
  final bool Function(CategoryRow)? hidden;
  final String? selectedId;
  final ValueChanged<CategoryRow>? onPick;
  final ValueChanged<CategoryMove>? onMove;

  @override
  State<CategoryTree> createState() => _CategoryTreeState();
}

class _CategoryTreeState extends State<CategoryTree> {
  static const _previewLimit = 3;
  final _open = <String>{};
  final _scroll = ScrollController();
  final _listKey = GlobalKey();
  Timer? _autoScroll;
  Offset? _pointer;
  String? _picked;
  String? _dragging;
  CategoryMove? _hover;

  @override
  void dispose() {
    _autoScroll?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(CategoryTree oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.type != widget.type ||
        (oldWidget.onMove != null && widget.onMove == null)) {
      _open.clear();
      _picked = null;
      _dragging = null;
      _hover = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = AppLocalizations.of(context)!;
    final colors = Theme.of(context).extension<MoneyTokens>()!;
    final branches = widget.layout.branches(
      widget.type,
      eligible: widget.eligible,
    );
    if (branches.isEmpty) return Center(child: Text(copy.categoryEmpty));
    final reordering = widget.onMove != null;

    return ListView(
      key: _listKey,
      controller: _scroll,
      padding: EdgeInsets.zero,
      children: [
        for (final (index, branch) in branches.indexed) ...[
          if (index > 0)
            Divider(height: 1, thickness: 1, color: colors.divider),
          _entry(
            branch.parent,
            selectable: branch.selectable,
            extendsBranch: branch.children.isNotEmpty,
          ),
          ..._children(branch, copy, reordering, colors),
        ],
      ],
    );
  }

  List<Widget> _children(
    CategoryBranch branch,
    AppLocalizations copy,
    bool reordering,
    MoneyTokens colors,
  ) {
    final hasMore = !reordering && branch.children.length > _previewLimit;
    final expanded = _open.contains(branch.parent.id);
    final visible = hasMore && !expanded
        ? branch.children.take(_previewLimit).toList()
        : branch.children;
    return [
      for (final (index, child) in visible.indexed)
        _entry(
          child,
          selectable: true,
          lastChild: !hasMore && index == visible.length - 1,
        ),
      if (hasMore)
        CustomPaint(
          painter: _Connector(
            colors.muted.withValues(alpha: .8),
            child: true,
            last: true,
          ),
          child: Semantics(
            expanded: expanded,
            button: true,
            label: expanded
                ? copy.categoryCollapse(categoryName(copy, branch.parent))
                : copy.categoryExpand(categoryName(copy, branch.parent)),
            child: InkWell(
              onTap: () => setState(() {
                if (!_open.remove(branch.parent.id)) {
                  _open.add(branch.parent.id);
                }
              }),
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 60),
                child: SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      ExcludeSemantics(
                        child: Text(
                          expanded
                              ? copy.categoryShowLess
                              : copy.categoryShowMore,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: colors.accent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        expanded ? Icons.expand_less : Icons.expand_more,
                        size: 16,
                        color: colors.accent,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
    ];
  }

  Widget _entry(
    CategoryRow row, {
    required bool selectable,
    bool lastChild = false,
    bool extendsBranch = false,
  }) {
    final child = row.parentId != null;
    final colors = Theme.of(context).extension<MoneyTokens>()!;
    final copy = AppLocalizations.of(context)!;
    final name = categoryName(copy, row);
    final reordering = widget.onMove != null;
    final selected = widget.selectedId == row.id;
    final highlighted = _hover?.target == row.id ? _hover?.position : null;
    final parentTarget = highlighted == DropPosition.inside;
    final background = parentTarget || _dragging == row.id || _picked == row.id
        ? Color.alphaBlend(colors.accent.withValues(alpha: .14), colors.surface)
        : colors.surface;
    final border = switch (highlighted) {
      DropPosition.before => Border(
        top: BorderSide(color: colors.accent, width: 2),
      ),
      DropPosition.after => Border(
        bottom: BorderSide(color: colors.accent, width: 2),
      ),
      DropPosition.inside => Border.all(color: colors.accent, width: 2),
      null => null,
    };
    final body = Padding(
      padding: EdgeInsetsDirectional.only(
        start: child ? 60 : 20,
        end: reordering ? 8 : 20,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: child ? 52 : 56),
        child: Row(
          children: [
            _CategoryAvatar(row: row, small: child),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                name,
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  color: selectable ? colors.text : colors.muted,
                ),
              ),
            ),
            if (widget.hidden?.call(row) ?? false)
              Tooltip(
                message: copy.categoryHidden,
                child: Icon(
                  Icons.visibility_off_outlined,
                  size: 18,
                  color: colors.muted,
                ),
              ),
            if (selected) Icon(Icons.check, size: 20, color: colors.accent),
            if (reordering) _handle(row, name, copy, colors),
          ],
        ),
      ),
    );
    final entry = DecoratedBox(
      decoration: BoxDecoration(color: background, border: border),
      child: Stack(
        alignment: AlignmentDirectional.centerEnd,
        children: [
          CustomPaint(
            foregroundPainter: _Connector(
              colors.muted.withValues(alpha: .8),
              child: child,
              last: lastChild,
              extendsBranch: extendsBranch,
            ),
            child: Semantics(
              selected: widget.onPick != null && selectable ? selected : null,
              child: InkWell(
                onTap: selectable && widget.onPick != null
                    ? () => widget.onPick!(row)
                    : null,
                child: body,
              ),
            ),
          ),
          if (parentTarget)
            PositionedDirectional(
              end: 12,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.accent,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    child: Text(
                      copy.categoryNewParent,
                      style: TextStyle(fontSize: 13, color: colors.onAccent),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    if (!reordering) return KeyedSubtree(key: ValueKey(row.id), child: entry);
    return Builder(
      key: ValueKey(row.id),
      builder: (rowContext) => DragTarget<String>(
        onWillAcceptWithDetails: (details) => DropPosition.values.any(
          (position) => widget.layout.canMove((
            source: details.data,
            target: row.id,
            position: position,
          )),
        ),
        onMove: (details) {
          final move = _dropAt(
            rowContext,
            details.data,
            row.id,
            details.offset,
          );
          if (move != _hover) setState(() => _hover = move);
        },
        onLeave: (_) {
          if (_hover?.target == row.id) setState(() => _hover = null);
        },
        onAcceptWithDetails: (details) {
          final move = _dropAt(
            rowContext,
            details.data,
            row.id,
            details.offset,
          );
          if (move != null) _commit(move);
        },
        builder: (_, _, _) => GestureDetector(
          onTapUp: _picked == null
              ? null
              : (details) {
                  final move = _dropAt(
                    rowContext,
                    _picked!,
                    row.id,
                    details.globalPosition,
                  );
                  if (move != null) _commit(move);
                },
          child: entry,
        ),
      ),
    );
  }

  Widget _handle(
    CategoryRow row,
    String name,
    AppLocalizations copy,
    MoneyTokens colors,
  ) {
    final icon = Icon(Icons.drag_indicator, color: colors.muted);
    return Focus(
      onKeyEvent: (_, event) =>
          event is KeyDownEvent && _keyMove(row, event.logicalKey)
          ? KeyEventResult.handled
          : KeyEventResult.ignored,
      child: Draggable<String>(
        data: row.id,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        maxSimultaneousDrags: 1,
        onDragStarted: () => setState(() {
          _dragging = row.id;
          _picked = null;
        }),
        onDragUpdate: (details) => _trackDrag(details.globalPosition),
        onDragEnd: (_) {
          _autoScroll?.cancel();
          _autoScroll = null;
          _pointer = null;
          if (mounted) {
            setState(() {
              _dragging = null;
              _hover = null;
            });
          }
        },
        feedback: Material(
          color: colors.surface,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(name, style: TextStyle(color: colors.text)),
          ),
        ),
        child: Semantics(
          hint: copy.categoryMoveKeys,
          toggled: _picked == row.id,
          child: IconButton(
            tooltip: copy.categoryMove(name),
            onPressed: () => _selectHandle(row),
            icon: icon,
          ),
        ),
      ),
    );
  }

  void _selectHandle(CategoryRow row) {
    final picked = _picked;
    if (picked == null || picked == row.id) {
      setState(() => _picked = picked == null ? row.id : null);
      return;
    }
    final source = widget.layout.byId[picked];
    final position = row.parentId == null && source?.parentId != null
        ? DropPosition.inside
        : DropPosition.before;
    final move = (source: picked, target: row.id, position: position);
    if (widget.layout.canMove(move)) _commit(move);
  }

  CategoryMove? _dropAt(
    BuildContext context,
    String source,
    String target,
    Offset offset,
  ) {
    final box = context.findRenderObject()! as RenderBox;
    final fraction = box.globalToLocal(offset).dy / box.size.height;
    final inside = (
      source: source,
      target: target,
      position: DropPosition.inside,
    );
    if (fraction > .25 && fraction < .75 && widget.layout.canMove(inside)) {
      return inside;
    }
    final move = (
      source: source,
      target: target,
      position: fraction < .5 ? DropPosition.before : DropPosition.after,
    );
    return widget.layout.canMove(move) ? move : null;
  }

  bool _keyMove(CategoryRow row, LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.escape) {
      setState(() => _picked = null);
      return true;
    }
    final branches = widget.layout.branches(row.type);
    final siblings = row.parentId == null
        ? branches.map((branch) => branch.parent).toList()
        : branches
              .firstWhere((branch) => branch.parent.id == row.parentId)
              .children;
    final index = siblings.indexOf(row);
    final down = key == LogicalKeyboardKey.arrowDown;
    final up = key == LogicalKeyboardKey.arrowUp;
    CategoryMove? move;
    if (down || up) {
      final next = index + (down ? 1 : -1);
      if (next >= 0 && next < siblings.length) {
        move = (
          source: row.id,
          target: siblings[next].id,
          position: down ? DropPosition.after : DropPosition.before,
        );
      }
    } else if (key == LogicalKeyboardKey.arrowLeft && row.parentId != null) {
      move = (
        source: row.id,
        target: row.parentId!,
        position: DropPosition.after,
      );
    } else if (key == LogicalKeyboardKey.arrowRight &&
        row.parentId == null &&
        index > 0) {
      move = (
        source: row.id,
        target: siblings[index - 1].id,
        position: DropPosition.inside,
      );
    } else {
      return false;
    }
    if (move != null && widget.layout.canMove(move)) _commit(move);
    return true;
  }

  void _commit(CategoryMove move) {
    setState(() {
      _picked = null;
      _hover = null;
    });
    widget.onMove?.call(move);
  }

  void _trackDrag(Offset pointer) {
    _pointer = pointer;
    _autoScroll ??= Timer.periodic(const Duration(milliseconds: 16), (_) {
      final box = _listKey.currentContext?.findRenderObject();
      if (box is! RenderBox || !_scroll.hasClients || _pointer == null) return;
      final y = box.globalToLocal(_pointer!).dy;
      final edge = y < 32
          ? -10
          : y > box.size.height - 40
          ? 10
          : 0;
      if (edge == 0) return;
      final position = _scroll.position;
      final next = (_scroll.offset + edge)
          .clamp(position.minScrollExtent, position.maxScrollExtent)
          .toDouble();
      if (next != _scroll.offset) _scroll.jumpTo(next);
    });
  }
}

class _CategoryAvatar extends StatelessWidget {
  const _CategoryAvatar({required this.row, required this.small});

  final CategoryRow row;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<MoneyTokens>()!;
    final key = (row.systemKey ?? row.icon ?? '').split('.');
    final icon = switch (key.length > 1 ? key[1] : '') {
      'food_and_drink' => Icons.restaurant,
      'transport' => Icons.directions_car_outlined,
      'family' => Icons.people_outline,
      'entertainment' => Icons.local_activity_outlined,
      'education' => Icons.school_outlined,
      'shopping' => Icons.shopping_bag_outlined,
      'health' => Icons.favorite_border,
      'salary' ||
      'wallet' ||
      'deposit' => Icons.account_balance_wallet_outlined,
      _ => Icons.label_outline,
    };
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: small ? 32 : 40,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              colors.accent.withValues(alpha: .12),
              colors.surface,
            ),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 20, color: colors.accent),
        ),
      ),
    );
  }
}

class _Connector extends CustomPainter {
  const _Connector(
    this.color, {
    required this.child,
    required this.last,
    this.extendsBranch = false,
  });

  final Color color;
  final bool child;
  final bool last;
  final bool extendsBranch;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    if (child) {
      final middle = size.height / 2;
      canvas.drawLine(
        const Offset(40.5, 0),
        Offset(40.5, last ? middle : size.height),
        paint,
      );
      canvas.drawLine(Offset(40.5, middle), Offset(54, middle), paint);
    } else if (extendsBranch) {
      canvas.drawLine(
        Offset(40.5, size.height - 8),
        Offset(40.5, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Connector old) =>
      old.color != color ||
      old.child != child ||
      old.last != last ||
      old.extendsBranch != extendsBranch;
}
