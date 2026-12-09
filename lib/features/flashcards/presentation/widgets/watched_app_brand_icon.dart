import 'package:material_ui/material_ui.dart';

/// Supported Doomscroll Shield app brand vector styles.
enum WatchedAppBrand {
  tiktok,
  instagram,
  youtube,
  facebook,
  x,
  reddit,
  generic,
}

/// Crisp offline vector brand icon rendered via [CustomPainter] for
/// Doomscroll Shield "Watched apps" filter chips.
class WatchedAppBrandIcon extends StatelessWidget {
  const WatchedAppBrandIcon({
    super.key,
    required this.packageName,
    required this.color,
    this.selected = false,
    this.size = 18,
    this.fallbackIcon,
  });

  final String packageName;
  final Color color;
  final bool selected;
  final double size;
  final IconData? fallbackIcon;

  static WatchedAppBrand brandForPackage(String packageName) {
    switch (packageName) {
      case 'com.zhiliaoapp.musically':
      case 'com.ss.android.ugc.trill':
        return WatchedAppBrand.tiktok;
      case 'com.instagram.android':
        return WatchedAppBrand.instagram;
      case 'com.google.android.youtube':
        return WatchedAppBrand.youtube;
      case 'com.facebook.katana':
      case 'com.facebook.lite':
        return WatchedAppBrand.facebook;
      case 'com.twitter.android':
        return WatchedAppBrand.x;
      case 'com.reddit.frontpage':
        return WatchedAppBrand.reddit;
      default:
        return WatchedAppBrand.generic;
    }
  }

  WatchedAppBrand get brand => brandForPackage(packageName);

  @override
  Widget build(BuildContext context) {
    final WatchedAppBrand resolvedBrand = brand;
    if (resolvedBrand == WatchedAppBrand.generic) {
      return SizedBox(
        width: size,
        height: size,
        child: Center(
          child: Icon(
            fallbackIcon ?? Icons.apps_rounded,
            size: size * 0.9,
            color: color,
          ),
        ),
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        size: Size.square(size),
        painter: _WatchedAppBrandPainter(
          brand: resolvedBrand,
          color: color,
          selected: selected,
        ),
      ),
    );
  }
}

class _WatchedAppBrandPainter extends CustomPainter {
  const _WatchedAppBrandPainter({
    required this.brand,
    required this.color,
    required this.selected,
  });

  final WatchedAppBrand brand;
  final Color color;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);

    switch (brand) {
      case WatchedAppBrand.tiktok:
        _paintTikTok(canvas);
      case WatchedAppBrand.instagram:
        _paintInstagram(canvas);
      case WatchedAppBrand.youtube:
        _paintYouTube(canvas);
      case WatchedAppBrand.facebook:
        _paintFacebook(canvas);
      case WatchedAppBrand.x:
        _paintX(canvas);
      case WatchedAppBrand.reddit:
        _paintReddit(canvas);
      case WatchedAppBrand.generic:
        break;
    }

    canvas.restore();
  }

  void _paintTikTok(Canvas canvas) {
    final Path notePath = Path()
      // Top flag curving smoothly into the vertical stem.
      ..moveTo(18.9, 9.2)
      ..cubicTo(16.2, 9.2, 14.3, 7.3, 13.9, 4.1)
      // Vertical stem descending into the note head.
      ..lineTo(13.9, 15.2)
      // Open C-shaped bowl at the bottom left.
      ..cubicTo(13.9, 17.7, 11.9, 19.6, 9.4, 19.6)
      ..cubicTo(6.9, 19.6, 5.1, 17.7, 5.1, 15.3)
      ..cubicTo(5.1, 13.0, 6.8, 11.2, 9.2, 11.1);

    Paint strokePaint(Color strokeColor) => Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    final double accentAlpha = selected ? 0.85 : 0.72;

    // Subtle cyan upper-left offset.
    canvas.save();
    canvas.translate(-0.95, -0.7);
    canvas.drawPath(
      notePath,
      strokePaint(const Color(0xFF25F4EE).withValues(alpha: accentAlpha)),
    );
    canvas.restore();

    // Subtle magenta lower-right offset.
    canvas.save();
    canvas.translate(0.95, 0.7);
    canvas.drawPath(
      notePath,
      strokePaint(const Color(0xFFFE2C55).withValues(alpha: accentAlpha)),
    );
    canvas.restore();

    // Primary crisp foreground glyph matching chip selection state.
    canvas.drawPath(notePath, strokePaint(color));
  }

  void _paintInstagram(Canvas canvas) {
    final Paint strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1
      ..isAntiAlias = true;

    final RRect frame = RRect.fromLTRBR(
      3.1,
      3.1,
      20.9,
      20.9,
      const Radius.circular(5.3),
    );
    canvas.drawRRect(frame, strokePaint);
    canvas.drawCircle(const Offset(12.0, 12.0), 4.0, strokePaint);

    final Paint dotPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawCircle(const Offset(17.15, 6.85), 1.25, dotPaint);
  }

  void _paintYouTube(Canvas canvas) {
    final Path badgePath = Path()
      ..fillType = PathFillType.evenOdd
      ..addRRect(
        RRect.fromLTRBR(
          1.5,
          4.6,
          22.5,
          19.4,
          const Radius.circular(4.4),
        ),
      )
      ..moveTo(9.8, 8.6)
      ..lineTo(9.8, 15.4)
      ..lineTo(15.9, 12.0)
      ..close();

    canvas.drawPath(
      badgePath,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  void _paintFacebook(Canvas canvas) {
    final Path circlePath = Path()
      ..addOval(Rect.fromCircle(center: const Offset(12.0, 12.0), radius: 9.8));

    final Path fCutout = Path()
      ..moveTo(10.6, 22.4)
      ..lineTo(10.6, 14.5)
      ..lineTo(8.3, 14.5)
      ..lineTo(8.3, 12.0)
      ..lineTo(10.6, 12.0)
      ..lineTo(10.6, 9.8)
      ..cubicTo(10.6, 7.2, 12.1, 5.8, 14.5, 5.8)
      ..lineTo(16.5, 5.8)
      ..lineTo(16.5, 8.2)
      ..lineTo(15.0, 8.2)
      ..cubicTo(13.8, 8.2, 13.5, 8.8, 13.5, 9.9)
      ..lineTo(13.5, 12.0)
      ..lineTo(16.2, 12.0)
      ..lineTo(15.7, 14.5)
      ..lineTo(13.5, 14.5)
      ..lineTo(13.5, 22.4)
      ..close();

    final Path badge = Path.combine(
      PathOperation.difference,
      circlePath,
      fCutout,
    );

    canvas.drawPath(
      badge,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  void _paintX(Canvas canvas) {
    final Paint fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final Path outerBackslash = Path()
      ..moveTo(2.7, 3.0)
      ..lineTo(8.3, 3.0)
      ..lineTo(21.3, 21.0)
      ..lineTo(15.7, 21.0)
      ..close();

    final Path innerBackslash = Path()
      ..moveTo(5.3, 4.7)
      ..lineTo(7.3, 4.7)
      ..lineTo(18.7, 19.3)
      ..lineTo(16.7, 19.3)
      ..close();

    final Path hollowBackslash = Path.combine(
      PathOperation.difference,
      outerBackslash,
      innerBackslash,
    );

    final Path slashBar = Path()
      ..moveTo(19.9, 3.0)
      ..lineTo(17.3, 3.0)
      ..lineTo(4.1, 21.0)
      ..lineTo(6.7, 21.0)
      ..close();

    // Clip the `/` stroke cleanly behind the outer `\` band so the double-stroke
    // silhouette interlocks with razor-sharp precision.
    final Path clippedSlash = Path.combine(
      PathOperation.difference,
      slashBar,
      outerBackslash,
    );

    canvas.drawPath(clippedSlash, fillPaint);
    canvas.drawPath(hollowBackslash, fillPaint);
  }

  void _paintReddit(Canvas canvas) {
    final Paint fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // Antenna stem + tip ball.
    final Path antenna = Path()
      ..moveTo(12.0, 9.0)
      ..quadraticBezierTo(13.1, 4.1, 17.2, 4.8);
    canvas.drawPath(
      antenna,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.65
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true,
    );
    canvas.drawCircle(const Offset(18.1, 5.0), 1.65, fillPaint);

    // Classic alien head silhouette with side ears.
    final Path headAndEars = Path()
      ..addOval(
        Rect.fromCenter(
          center: const Offset(12.0, 14.3),
          width: 15.2,
          height: 11.2,
        ),
      )
      ..addOval(Rect.fromCircle(center: const Offset(4.4, 12.8), radius: 2.05))
      ..addOval(Rect.fromCircle(center: const Offset(19.6, 12.8), radius: 2.05));

    // Two circular eyes + friendly smile cutout.
    final Path faceCutouts = Path()
      ..addOval(Rect.fromCircle(center: const Offset(9.1, 13.7), radius: 1.45))
      ..addOval(Rect.fromCircle(center: const Offset(14.9, 13.7), radius: 1.45))
      ..moveTo(9.2, 16.45)
      ..quadraticBezierTo(12.0, 18.25, 14.8, 16.45)
      ..quadraticBezierTo(12.0, 17.2, 9.2, 16.45)
      ..close();

    final Path headSilhouette = Path.combine(
      PathOperation.difference,
      headAndEars,
      faceCutouts,
    );

    canvas.drawPath(headSilhouette, fillPaint);
  }

  @override
  bool shouldRepaint(covariant _WatchedAppBrandPainter oldDelegate) {
    return oldDelegate.brand != brand ||
        oldDelegate.color != color ||
        oldDelegate.selected != selected;
  }
}
