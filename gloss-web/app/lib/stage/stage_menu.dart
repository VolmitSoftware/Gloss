import 'package:arcane_ui/arcane_ui.dart';

import '../frame/reading_order.dart';

/// Where a menu of a stage hangs, and what is in it.
typedef StageMenuAt = ({PointerSpot at, List<ArcaneMenuItem> items});

/// The menu of a right press on a picture. The picture stands in a box [id];
/// a point of it becomes a place of the window through [of].
class StageMenu extends StatelessWidget {
  const StageMenu(this.open, {required this.label, required this.onClose});

  final StageMenuAt open;
  final String label;
  final VoidCallback onClose;

  static StageMenuAt? of(
    BuildContext context,
    String id,
    double x,
    double y,
    List<ArcaneMenuItem> items,
  ) {
    final BoxArea? area = PageWindow.of(context).areaOf(id);
    return items.isEmpty || area == null
        ? null
        : (
            at: PointerSpot(area.left + x, area.top + y, at: Duration.zero),
            items: items,
          );
  }

  @override
  Widget build(BuildContext context) => StyledBox(
    reading: pageReading(context),
    children: <Widget>[
      ArcaneDropdownMenu(
        menuLabel: label,
        isOpen: true,
        at: open.at,
        items: open.items,
        onOpenChange: (bool isOpen) {
          if (!isOpen) onClose();
        },
      ),
    ],
  );
}
