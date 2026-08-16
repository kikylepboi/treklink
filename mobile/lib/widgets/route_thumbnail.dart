import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme.dart';
import '../utils/geo.dart';

/// Menggambar polyline rute langsung di kanvas.
///
/// Google Maps dipakai pada layar pelacakan aktif, tempat peta memang
/// dibutuhkan. Untuk thumbnail di feed dan riwayat, memuat puluhan
/// GoogleMap sekaligus boros memori dan menghabiskan kuota Static Maps,
/// jadi bentuk rutenya digambar sendiri.
class RouteThumbnail extends StatelessWidget {
  const RouteThumbnail({
    super.key,
    required this.points,
    this.color = Palette.route,
    this.strokeWidth = 3,
    this.showGrid = true,
    this.showEndpoints = true,
    this.padding = 16,
  });

  final List<({double lat, double lng})> points;
  final Color color;
  final double strokeWidth;
  final bool showGrid, showEndpoints;
  final double padding;

  factory RouteThumbnail.fromRoute(RoutePath route, {Color? color, double? stroke}) =>
      RouteThumbnail(
        points: route.points,
        color: color ?? Palette.route,
        strokeWidth: stroke ?? 3,
      );

  factory RouteThumbnail.fromTrack(List<TrackPoint> track, {Color? color}) =>
      RouteThumbnail(
        points: track.map((p) => (lat: p.lat, lng: p.lng)).toList(),
        color: color ?? Palette.signal,
        strokeWidth: 4,
        showGrid: false,
      );

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _RoutePainter(points, color, strokeWidth, showGrid, showEndpoints, padding),
        size: Size.infinite,
      );
}

class _RoutePainter extends CustomPainter {
  _RoutePainter(this.pts, this.color, this.stroke, this.grid, this.ends, this.pad);

  final List<({double lat, double lng})> pts;
  final Color color;
  final double stroke, pad;
  final bool grid, ends;

  @override
  void paint(Canvas canvas, Size size) {
    if (grid) {
      final gridPaint = Paint()
        ..color = Palette.ink.withValues(alpha: 0.05)
        ..strokeWidth = 1;
      for (var i = 1; i < 5; i++) {
        canvas.drawLine(Offset(0, size.height * i / 5),
            Offset(size.width, size.height * i / 5), gridPaint);
        canvas.drawLine(Offset(size.width * i / 5, 0),
            Offset(size.width * i / 5, size.height), gridPaint);
      }
    }

    if (pts.length < 2) return;

    var minLat = pts.first.lat, maxLat = pts.first.lat;
    var minLng = pts.first.lng, maxLng = pts.first.lng;
    for (final p in pts) {
      minLat = p.lat < minLat ? p.lat : minLat;
      maxLat = p.lat > maxLat ? p.lat : maxLat;
      minLng = p.lng < minLng ? p.lng : minLng;
      maxLng = p.lng > maxLng ? p.lng : maxLng;
    }

    // Bujur dikoreksi kosinus lintang, kalau tidak rute jadi gepeng
    // pada lintang jauh dari khatulistiwa.
    final double kx = (minLat + maxLat) / 2 * 3.14159265358979 / 180;
    final double cosLat = math.cos(kx);
    final double spanX = math.max(1e-9, (maxLng - minLng) * cosLat);
    final double spanY = math.max(1e-9, maxLat - minLat);

    // Skala terkecil dari dua sumbu agar seluruh rute muat tanpa terpotong.
    final double scale = math.min(
      (size.width - pad * 2) / spanX,
      (size.height - pad * 2) / spanY,
    );
    final double offsetX = (size.width - spanX * scale) / 2;
    final double offsetY = (size.height - spanY * scale) / 2;

    Offset project(({double lat, double lng}) p) => Offset(
          (p.lng - minLng) * cosLat * scale + offsetX,
          size.height - ((p.lat - minLat) * scale + offsetY),
        );

    final path = Path()..moveTo(project(pts.first).dx, project(pts.first).dy);
    for (final p in pts.skip(1)) {
      final o = project(p);
      path.lineTo(o.dx, o.dy);
    }

    // Lapisan bawah lebih tebal dan transparan memberi kesan jejak.
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = color.withValues(alpha: 0.22)
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = color
        ..strokeWidth = stroke * 0.55
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    if (ends) {
      final start = project(pts.first), end = project(pts.last);
      canvas.drawCircle(start, 4.5, Paint()..color = Colors.white);
      canvas.drawCircle(
          start,
          4.5,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = color
            ..strokeWidth = 2.5);
      canvas.drawCircle(end, 4.5, Paint()..color = Palette.effort);
      canvas.drawCircle(
          end,
          4.5,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = Colors.white
            ..strokeWidth = 2);
    }
  }

  @override
  bool shouldRepaint(_RoutePainter old) =>
      old.pts.length != pts.length || old.color != color;
}
