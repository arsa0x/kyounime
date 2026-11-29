import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

class ExtensionExploreCard extends StatelessWidget {
  const ExtensionExploreCard({
    super.key,
    required this.onExplore,
    required this.onInstall,
  });

  final VoidCallback onExplore;
  final VoidCallback onInstall;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF382B58), Color(0xFF28213F), Color(0xFF181825)],
        ),
      ),
      child: Stack(
        children: [
          const Positioned(
            right: -4,
            top: 0,
            width: 210,
            height: 245,
            child: CustomPaint(painter: _AnimeBannerPainter()),
          ),
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: 230,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      const Color(0xFF28213F).withValues(alpha: 0),
                      const Color(0xFF181825).withValues(alpha: 0.16),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.mauve.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'THE WORLD OF ANIME & MANGA',
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.pink,
                      letterSpacing: 1.0,
                      fontWeight: FontWeight.w800,
                      fontSize: 9,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 235),
                  child: Text(
                    'Find your next\nworld to explore.',
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      height: 1.08,
                      letterSpacing: -0.6,
                      color: AppColors.text,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 225),
                  child: Text(
                    'Bring your favorite anime and manga sources together.',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.subtext0,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    FilledButton.icon(
                      onPressed: onExplore,
                      icon: const Icon(Icons.explore_rounded, size: 18),
                      label: const Text('Explore sources'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.mauve,
                        foregroundColor: AppColors.crust,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 13,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    IconButton.filledTonal(
                      tooltip: 'Install from ZIP',
                      onPressed: onInstall,
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.text.withValues(alpha: 0.10),
                        foregroundColor: AppColors.text,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.file_upload_outlined),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Positioned(
            right: 14,
            bottom: 12,
            child: Text(
              'KYOUNIME  /  DISCOVER',
              style: textTheme.labelSmall?.copyWith(
                color: AppColors.text.withValues(alpha: 0.42),
                letterSpacing: 1.2,
                fontSize: 8,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimeBannerPainter extends CustomPainter {
  const _AnimeBannerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 210;
    canvas.save();
    canvas.scale(scale);

    final halo = Paint()..color = const Color(0xFFB4BEFE).withValues(alpha: 0.13);
    canvas.drawCircle(const Offset(126, 98), 88, halo);

    final glow = Paint()..color = const Color(0xFFF5C2E7).withValues(alpha: 0.12);
    canvas.drawCircle(const Offset(152, 70), 48, glow);

    final hair = Paint()..color = const Color(0xFF171525);
    final hairAccent = Paint()..color = const Color(0xFF75649D);
    final skin = Paint()..color = const Color(0xFFF0C6C7);
    final shadow = Paint()..color = const Color(0xFFB77F9E);
    final outfit = Paint()..color = const Color(0xFF75649D);
    final detail = Paint()
      ..color = const Color(0xFFF5C2E7)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // Shoulder and uniform silhouette.
    final body = Path()
      ..moveTo(38, 245)
      ..quadraticBezierTo(48, 190, 89, 177)
      ..lineTo(145, 177)
      ..quadraticBezierTo(190, 190, 205, 245)
      ..close();
    canvas.drawPath(body, outfit);

    final collar = Path()
      ..moveTo(91, 180)
      ..lineTo(117, 215)
      ..lineTo(144, 180)
      ..lineTo(132, 174)
      ..lineTo(105, 174)
      ..close();
    canvas.drawPath(collar, Paint()..color = const Color(0xFF29213F));

    // Hair behind the face.
    final backHair = Path()
      ..moveTo(66, 93)
      ..quadraticBezierTo(58, 24, 120, 18)
      ..quadraticBezierTo(187, 12, 181, 92)
      ..lineTo(171, 178)
      ..quadraticBezierTo(143, 202, 112, 178)
      ..lineTo(76, 160)
      ..close();
    canvas.drawPath(backHair, hair);

    // Face and neck.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(91, 72, 66, 102),
        const Radius.circular(30),
      ),
      skin,
    );
    canvas.drawRect(const Rect.fromLTWH(109, 159, 31, 31), shadow);

    // Side locks and fringe.
    final fringe = Path()
      ..moveTo(66, 91)
      ..quadraticBezierTo(65, 28, 122, 23)
      ..quadraticBezierTo(171, 19, 179, 75)
      ..lineTo(157, 93)
      ..lineTo(145, 65)
      ..lineTo(127, 91)
      ..lineTo(113, 67)
      ..lineTo(91, 100)
      ..lineTo(82, 80)
      ..close();
    canvas.drawPath(fringe, hair);
    canvas.drawPath(
      Path()
        ..moveTo(77, 91)
        ..quadraticBezierTo(52, 122, 79, 173)
        ..lineTo(96, 158)
        ..lineTo(91, 108)
        ..close(),
      hairAccent,
    );
    canvas.drawPath(
      Path()
        ..moveTo(155, 83)
        ..quadraticBezierTo(190, 112, 163, 176)
        ..lineTo(151, 160)
        ..lineTo(158, 111)
        ..close(),
      hairAccent,
    );

    // Eyes and small facial details.
    canvas.drawLine(const Offset(105, 119), const Offset(119, 119), detail);
    canvas.drawLine(const Offset(135, 119), const Offset(148, 119), detail);
    final eye = Paint()..color = const Color(0xFF54466F);
    canvas.drawOval(const Rect.fromLTWH(109, 116, 5, 8), eye);
    canvas.drawOval(const Rect.fromLTWH(138, 116, 5, 8), eye);
    canvas.drawLine(const Offset(126, 139), const Offset(130, 140), detail);

    // Hair shine and floating sparkles.
    canvas.drawPath(
      Path()
        ..moveTo(91, 48)
        ..quadraticBezierTo(113, 27, 139, 37),
      detail,
    );
    canvas.drawCircle(const Offset(42, 72), 3, glow);
    canvas.drawCircle(const Offset(184, 38), 4, glow);
    canvas.drawCircle(const Offset(180, 154), 2.5, glow);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
