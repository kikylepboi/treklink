import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme.dart';
import '../utils/format.dart';
import 'common.dart';
import 'route_thumbnail.dart';

class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    required this.onToggleLike,
    required this.onOpenComments,
    this.trailing,
  });

  final Post post;
  final VoidCallback onToggleLike;
  final VoidCallback onOpenComments;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
            child: Row(
              children: [
                Avatar(name: post.name, colorHex: post.avatarColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Flexible(
                          child: Text(post.name,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                        ),
                        if (post.role == 'pelatih') ...[
                          const SizedBox(width: 6),
                          const Chip2('Pelatih', tone: Palette.effort),
                        ],
                      ]),
                      const SizedBox(height: 2),
                      Text(
                        '${activityLabels[post.activityType]} · ${timeAgo(post.createdAt)}',
                        style: const TextStyle(fontSize: 12, color: Palette.muted),
                      ),
                    ],
                  ),
                ),
                trailing ??
                    Chip2(
                      post.isValid ? 'Tervalidasi' : 'Tidak valid',
                      tone: post.isValid ? Palette.valid : Palette.warn,
                    ),
              ],
            ),
          ),

          if (post.contentText.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(13, 0, 13, 11),
              child: Text(post.contentText, style: const TextStyle(fontSize: 14, height: 1.45)),
            ),

          AspectRatio(
            aspectRatio: 16 / 10,
            child: post.isGym
                ? Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft, end: Alignment.bottomRight,
                        colors: [Color(0xFFF3EBE6), Color(0xFFE9DCD3)],
                      ),
                    ),
                    alignment: Alignment.center,
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('GYM',
                            style: TextStyle(
                                fontSize: 46, fontWeight: FontWeight.w800,
                                color: Palette.effort, height: 1)),
                        SizedBox(height: 6),
                        Text('SESI LATIHAN BEBAN', style: labelStyle),
                      ],
                    ),
                  )
                : Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft, end: Alignment.bottomRight,
                        colors: [Color(0xFFEAF0F1), Color(0xFFD9E5E7)],
                      ),
                    ),
                    child: post.route == null
                        ? const Center(child: Text('Rute tidak tersedia', style: labelStyle))
                        : RouteThumbnail.fromRoute(post.route!),
                  ),
          ),

          MetricRow(
            cells: post.isGym
                ? [
                    MetricCell(value: formatClock(post.durationS), label: 'Durasi'),
                    MetricCell(value: '${(post.durationS / 60).round()}', label: 'Menit aktif'),
                  ]
                : [
                    MetricCell(value: formatKm(post.distanceM), label: 'Km'),
                    MetricCell(value: formatClock(post.durationS), label: 'Waktu'),
                    MetricCell(value: formatPace(post.paceMinKm), label: 'Pace /km'),
                  ],
          ),

          Container(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Palette.line)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              children: [
                TextButton.icon(
                  onPressed: onToggleLike,
                  icon: Icon(post.likedByMe ? Icons.favorite : Icons.favorite_border,
                      size: 19, color: post.likedByMe ? Palette.effort : Palette.ink2),
                  label: Text('${post.likeCount}',
                      style: TextStyle(
                          color: post.likedByMe ? Palette.effort : Palette.ink2)),
                ),
                TextButton.icon(
                  onPressed: onOpenComments,
                  icon: const Icon(Icons.mode_comment_outlined, size: 18, color: Palette.ink2),
                  label: Text('${post.commentCount}',
                      style: const TextStyle(color: Palette.ink2)),
                ),
                const Spacer(),
                if (!post.isGym)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Chip2('Deviasi ${post.deviationPct.toStringAsFixed(2)}%'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
