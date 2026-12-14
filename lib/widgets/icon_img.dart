import 'package:flutter/widgets.dart';

import '../theme/palette.dart';

/// One of the authored icons: `assets/art/icon_<name>.png` (ink line art).
/// Tinted with [color] when given. Shows nothing if the file is missing.
class IconImg extends StatelessWidget {
  const IconImg(this.name, {super.key, this.size = 28, this.color, this.semanticLabel});
  final String name;
  final double size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final img = Image.asset(
      'assets/art/icon_$name.png',
      width: size,
      height: size,
      color: color,
      colorBlendMode: color == null ? null : BlendMode.srcIn,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => SizedBox(width: size, height: size),
      semanticLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
    );
    return img;
  }
}

/// Default ink-coloured icon.
const Color iconInk = Palette.ink;
