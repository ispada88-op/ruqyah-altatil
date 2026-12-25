import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:roqia_altatil/services/haptic.dart';
import 'package:roqia_altatil/theme.dart';
import 'package:roqia_altatil/widgets/app_card.dart';

/// مربّع أيقونة بعنوان قصير يفتح [route].
class IconTile {
  const IconTile(this.label, this.route, {this.icon, this.iconWidget})
      : assert(icon != null || iconWidget != null);

  final String label;
  final String route;
  final IconData? icon;
  final Widget? iconWidget;
}

/// شبكة أيقونات بأعمدة متساوية.
class IconTileGrid extends StatelessWidget {
  const IconTileGrid({super.key, required this.tiles, required this.columns});

  final List<IconTile> tiles;
  final int columns;

  @override
  Widget build(BuildContext context) {
    const gap = 10.0;
    // شاشة ضيقة: أعمدة أقل حتى لا تنكسر الكلمات.
    final columns = MediaQuery.sizeOf(context).width < 350 && this.columns > 3
        ? 3
        : this.columns;
    return Column(
      children: [
        for (var i = 0; i < tiles.length; i += columns) ...[
          if (i > 0) const SizedBox(height: gap),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var j = i; j < i + columns; j++) ...[
                  if (j > i) const SizedBox(width: gap),
                  Expanded(
                    child: j < tiles.length
                        ? _Tile(tiles[j])
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.tile);

  final IconTile tile;

  @override
  Widget build(BuildContext context) {
    final c = PageColors(context);
    final radius = BorderRadius.circular(18);
    return MergeSemantics(
        child: Semantics(
      button: true,
      child: Material(
        color: c.isDark ? AppColors.darkSecondary : Colors.white,
        elevation: c.isDark ? 0 : 1.5,
        shadowColor: Colors.black.withValues(alpha: 0.12),
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: () {
            Haptic.light();
            // push لا go: الرجوع يعيده إلى موضعه نفسه في الصفحة.
            context.push(tile.route);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
            child: Column(
              children: [
                SizedBox(
                  height: 30,
                  child: tile.icon != null
                      ? Icon(tile.icon, color: c.teal, size: 27)
                      : DefaultTextStyle.merge(
                          style: TextStyle(color: c.teal),
                          child: tile.iconWidget!),
                ),
                const SizedBox(height: 6),
                // المربّع ضيق: الخط يكبر بحدّ، والأيقونة تكمل المعنى.
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.15,
                  child: Text(
                    tile.label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: AppTextStyles.caption(color: c.ink).copyWith(
                        fontSize: 13, fontWeight: FontWeight.w700, height: 1.3),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ));
  }
}
