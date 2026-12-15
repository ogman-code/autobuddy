import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import 'vehicle_photo.dart';

/// Foto des Fahrzeugs oder, ohne Foto, eine gezeichnete Studioaufnahme in der
/// eingetragenen Wagenfarbe. Die Zeichnung stellt bewusst kein bestimmtes
/// Modell dar.
class VehicleImage extends StatelessWidget {
  const VehicleImage({super.key, required this.vehicle});
  final Vehicle vehicle;

  @override
  Widget build(BuildContext context) => VehiclePhoto(
    name: vehicle.photoFile,
    placeholder: CustomPaint(
      painter: StudioCarPainter(paintColor(vehicle.color)),
      size: Size.infinite,
    ),
  );
}

/// Lackfarbe aus dem frei eingegebenen Text, in allen App-Sprachen.
Color paintColor(String? name) {
  final n = (name ?? '').toLowerCase();
  const table = <(List<String>, Color)>[
    (['schwarz', 'black', 'siyah', 'noir', 'nero', 'negro'], Color(0xFF2A2F37)),
    (['weiß', 'weiss', 'white', 'beyaz', 'blanc', 'bianc'], Color(0xFFE3E8EE)),
    (['silber', 'silver', 'gümüş', 'argent', 'plat'], Color(0xFFB4BDC8)),
    (['grau', 'gray', 'grey', 'gri', 'gris', 'anthra'], Color(0xFF6C7683)),
    (['rot', 'red', 'kırmızı', 'rouge', 'ross', 'rojo'], Color(0xFFC22B2B)),
    (['grün', 'green', 'yeşil', 'vert', 'verd'], Color(0xFF2E7A56)),
    (
      ['gelb', 'yellow', 'sarı', 'jaune', 'giall', 'amarill'],
      Color(0xFFE0B020),
    ),
    (['orange', 'turuncu', 'arancio', 'naranja'], Color(0xFFDB6A21)),
    (['braun', 'brown', 'kahve', 'brun', 'marr'], Color(0xFF70503C)),
    (['blau', 'blue', 'mavi', 'bleu', 'blu', 'azul'], Color(0xFF2A62C9)),
  ];
  for (final (words, color) in table) {
    if (words.any(n.contains)) return color;
  }
  return const Color(0xFF4A7FC4);
}

class StudioCarPainter extends CustomPainter {
  const StudioCarPainter(this.paint_);
  final Color paint_;

  @override
  void paint(Canvas canvas, Size size) {
    final full = Offset.zero & size;
    canvas.drawRect(
      full,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF12161C), Color(0xFF2A323D), Color(0xFF1A2028)],
          stops: [0, .62, 1],
        ).createShader(full),
    );
    final light = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * .5),
      width: size.width * 1.2,
      height: size.height * .9,
    );
    canvas.drawOval(
      light,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x668FB4E6), Color(0x008FB4E6)],
        ).createShader(light),
    );

    // Zeichenfläche 400 × 140, Räder stehen auf y = 137.
    final scale = math.min(size.width * .9 / 400, size.height * .62 / 140);
    canvas
      ..save()
      ..translate(
        (size.width - 400 * scale) / 2,
        size.height * .72 - 137 * scale,
      )
      ..scale(scale);

    canvas.drawOval(
      const Rect.fromLTWH(18, 127, 364, 20),
      Paint()
        ..color = const Color(0xB3000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );

    const front = Offset(88, 111);
    const rear = Offset(310, 111);
    final body = Path()
      ..moveTo(24, 118)
      ..quadraticBezierTo(12, 116, 12, 100)
      ..quadraticBezierTo(12, 84, 22, 77)
      ..quadraticBezierTo(60, 60, 122, 55)
      ..cubicTo(146, 36, 168, 21, 204, 18)
      ..cubicTo(246, 15, 280, 26, 318, 49)
      ..quadraticBezierTo(350, 50, 378, 56)
      ..quadraticBezierTo(388, 60, 388, 76)
      ..lineTo(389, 98)
      ..quadraticBezierTo(389, 116, 374, 118)
      ..close();
    final arches = Path()
      ..addOval(Rect.fromCircle(center: front, radius: 31))
      ..addOval(Rect.fromCircle(center: rear, radius: 31));

    const bounds = Rect.fromLTWH(0, 15, 400, 105);
    canvas
      ..drawPath(body, Paint()..color = const Color(0xFF0A0D11))
      ..drawPath(
        Path.combine(PathOperation.difference, body, arches),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(paint_, Colors.white, .45)!,
              Color.lerp(paint_, Colors.white, .1)!,
              paint_,
              Color.lerp(paint_, Colors.black, .6)!,
            ],
            stops: const [0, .42, .6, 1],
          ).createShader(bounds),
      );

    final glass = Path()
      ..moveTo(134, 55)
      ..cubicTo(154, 39, 174, 27, 206, 25)
      ..cubicTo(242, 23, 270, 32, 298, 50)
      ..quadraticBezierTo(300, 53, 294, 53)
      ..close();
    canvas
      ..drawPath(
        glass,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF5B6B80), Color(0xFF141A22), Color(0xFF0C1015)],
            stops: [0, .45, 1],
          ).createShader(const Rect.fromLTWH(130, 22, 170, 34)),
      )
      ..drawLine(
        const Offset(211, 24),
        const Offset(216, 54),
        Paint()
          ..color = const Color(0xFF0A0D11)
          ..strokeWidth = 5,
      );

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.4
      ..color = Colors.white.withValues(alpha: .4);
    canvas.drawPath(
      Path()
        ..moveTo(50, 74)
        ..quadraticBezierTo(200, 61, 376, 67),
      line,
    );
    final seam = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = Colors.black.withValues(alpha: .4);
    canvas
      ..drawPath(
        Path()
          ..moveTo(136, 57)
          ..quadraticBezierTo(128, 84, 136, 112),
        seam,
      )
      ..drawLine(const Offset(217, 56), const Offset(219, 113), seam)
      ..drawPath(
        Path()
          ..moveTo(294, 55)
          ..quadraticBezierTo(291, 70, 278, 88),
        seam,
      );
    final handle = Paint()..color = Colors.black.withValues(alpha: .45);
    for (final x in [194.0, 268.0]) {
      canvas.drawRRect(
        RRect.fromLTRBR(x, 71, x + 15, 74, const Radius.circular(2)),
        handle,
      );
    }
    canvas.drawLine(
      const Offset(124, 115),
      const Offset(274, 115),
      Paint()
        ..color = const Color(0xFF0A0D11)
        ..strokeWidth = 6,
    );

    final head = Path()
      ..moveTo(18, 82)
      ..lineTo(50, 72)
      ..quadraticBezierTo(48, 82, 20, 88)
      ..close();
    canvas
      ..drawPath(
        head,
        Paint()
          ..color = const Color(0xCCBFE0FF)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      )
      ..drawPath(head, Paint()..color = const Color(0xFFF2F8FF))
      ..drawRRect(
        RRect.fromLTRBR(366, 66, 388, 73, const Radius.circular(3)),
        Paint()..color = const Color(0xFFE5372E),
      );

    for (final center in const [front, rear]) {
      _wheel(canvas, center);
    }
    canvas.restore();
  }

  void _wheel(Canvas canvas, Offset center) {
    canvas
      ..drawCircle(center, 26, Paint()..color = const Color(0xFF0B0D10))
      ..drawCircle(center, 19, Paint()..color = const Color(0xFF39414B));
    final spoke = Paint()
      ..color = const Color(0xFFC3CCD6)
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 10; i++) {
      final a = i * math.pi / 5;
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(center + d * 4, center + d * 16.5, spoke);
    }
    canvas
      ..drawCircle(
        center,
        18.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xFFC3CCD6),
      )
      ..drawCircle(center, 4.5, Paint()..color = const Color(0xFF59636F));
  }

  @override
  bool shouldRepaint(StudioCarPainter old) => old.paint_ != paint_;
}

/// Fragt nach Kamera, Galerie oder Entfernen. `null` heißt: keine Änderung,
/// ein leerer Name: Foto entfernen.
Future<String?> choosePhoto(
  BuildContext context,
  WidgetRef ref, {
  required bool canRemove,
}) async {
  final l = context.l;
  final store = ref.read(photoStoreProvider);
  final choice = await showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (value, icon, label) in [
            ('camera', Icons.photo_camera_rounded, l.photoCamera),
            ('gallery', Icons.photo_library_rounded, l.photoGallery),
            if (canRemove)
              ('remove', Icons.delete_outline_rounded, l.photoRemove),
          ])
            ListTile(
              leading: Icon(icon),
              title: Text(label),
              onTap: () => Navigator.pop(context, value),
            ),
        ],
      ),
    ),
  );
  if (choice == null) return null;
  if (choice == 'remove') return '';
  try {
    return await store.pick(
      choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
    );
  } catch (_) {
    // Zugriff verweigert oder keine Kamera vorhanden.
    if (context.mounted) showMessage(context, l.errorGeneric);
    return null;
  }
}
