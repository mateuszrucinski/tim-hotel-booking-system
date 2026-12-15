import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class Landscape extends StatelessWidget {
  const Landscape({super.key});
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _Mountains(),
    child: const Center(
      child: FittedBox(
        child: Padding(
          padding: EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.landscape_outlined, size: 44, color: Colors.white),
              Text(
                'H O T E L',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 4,
                ),
              ),
              Text(
                'Panorama',
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 56,
                  color: Colors.white,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Mountains extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.clipRect(Offset.zero & size);
    canvas.drawColor(const Color(0xfff1d2a3), BlendMode.src);
    final paint = Paint()..color = const Color(0xffffefbd);
    canvas.drawCircle(Offset(.73 * w, .19 * h), size.shortestSide * .12, paint);
    const colors = [0xff92afa1, 0xff55877c, 0xff275e58, 0xff15453f, 0xff0a3434];
    for (var i = 0; i < colors.length; i++) {
      final path = Path()..moveTo(0, h);
      final random = math.Random(i);
      for (var j = 0; j <= 160; j++) {
        final x = j / 160;
        final y =
            .24 +
            i * .15 +
            .075 * math.sin(6 * x + i * 2) +
            .028 * math.cos(15 * x + i) +
            random.nextDouble() * .012;
        path.lineTo(x * w, y * h);
        if (i >= 3) {
          path.lineTo(
            x * w,
            h * y - random.nextDouble() * size.shortestSide * .055,
          );
          path.lineTo((x + .005) * w, y * h);
        }
      }
      path.lineTo(w, h);
      canvas.drawPath(path, paint..color = Color(colors[i]));
    }
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00123431), Color(0x99123431), Color(0x00123431)],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_Mountains oldDelegate) => false;
}
