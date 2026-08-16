import 'package:flutter/material.dart';
import '../theme.dart';
import '../utils/format.dart';

Color colorFromHex(String hex) =>
    Color(int.parse(hex.replaceFirst('#', 'FF'), radix: 16));

class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.colorHex = '#0B6E75', this.size = 38});
  final String name, colorHex;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: colorFromHex(colorHex), shape: BoxShape.circle),
        child: Text(
          initials(name),
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: size * 0.42,
          ),
        ),
      );
}

class Chip2 extends StatelessWidget {
  const Chip2(this.label, {super.key, this.tone = Palette.route, this.bg});
  final String label;
  final Color tone;
  final Color? bg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: bg ?? tone.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: tone.withValues(alpha: 0.25)),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 10, letterSpacing: 0.6, color: tone, fontWeight: FontWeight.w600)),
      );
}

class MetricCell extends StatelessWidget {
  const MetricCell({super.key, required this.value, required this.label});
  final String value, label;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: metricSmall),
          const SizedBox(height: 4),
          Text(label.toUpperCase(), style: labelStyle),
        ],
      );
}

class MetricRow extends StatelessWidget {
  const MetricRow({super.key, required this.cells});
  final List<MetricCell> cells;

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          color: Color(0xFFFAFCFC),
          border: Border(top: BorderSide(color: Palette.line)),
        ),
        child: IntrinsicHeight(
          child: Row(
            children: [
              for (var i = 0; i < cells.length; i++) ...[
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: cells[i],
                  ),
                ),
                if (i < cells.length - 1)
                  const VerticalDivider(width: 1, color: Palette.line),
              ],
            ],
          ),
        ),
      );
}

/// Pesan kosong yang menjelaskan langkah berikutnya, bukan sekadar
/// memberitahu bahwa datanya nihil.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.title, required this.body, this.action});
  final String title, body;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Text(body,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Palette.ink2, height: 1.5)),
              if (action != null) ...[const SizedBox(height: 18), action!],
            ],
          ),
        ),
      );
}

class ErrorNote extends StatelessWidget {
  const ErrorNote({super.key, required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Palette.ink2, height: 1.5)),
              if (onRetry != null) ...[
                const SizedBox(height: 16),
                OutlinedButton(onPressed: onRetry, child: const Text('Coba lagi')),
              ],
            ],
          ),
        ),
      );
}

void showMessage(BuildContext context, String text, {bool isError = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: isError ? Palette.warn : Palette.ink,
      behavior: SnackBarBehavior.floating,
    ));
}
