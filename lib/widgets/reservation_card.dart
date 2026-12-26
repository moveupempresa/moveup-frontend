import '../constants/atryum_typography.dart';
import 'package:flutter/material.dart';
import 'atryum_card.dart';
import 'atryum_cover_art.dart';

import '../config/api_config.dart';
import '../models/reservation.dart';
import 'finished_badge.dart';

class ReservationCard extends StatelessWidget {
  final Reservation reservation;
  final VoidCallback onTap;

  const ReservationCard({
    super.key,
    required this.reservation,
    required this.onTap,
  });

  static const _months = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    return '${local.day} ${_months[local.month - 1]}. ${local.year}';
  }

  (IconData, Color, String) _statusInfo(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return switch (reservation.status) {
      'confirmed' => (
        Icons.check_circle,
        dark ? Colors.green.shade300 : Colors.green.shade900,
        'Confirmado',
      ),
      'pending' => (Icons.hourglass_top, primary, 'Pendiente de aprobación'),
      'awaiting_payment' => (
        Icons.hourglass_bottom,
        !dark ? const Color(0xff844a08) : Colors.amber.shade800,
        'Esperando pago',
      ),
      'waitlisted' => (Icons.notifications_active, primary, 'Lista de espera'),
      _ => (
        Icons.info_outline,
        Theme.of(context).colorScheme.outline,
        reservation.status,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final rawStatusInfo = _statusInfo(context);
    final event = reservation.event;
    // Finished reservations keep the cover in color but everything else
    // (text, icons, the status pill) turns grey - see EventCard for the
    // same treatment on event listing cards.
    final isPast = reservation.isPast;
    final greyColor = Theme.of(context).colorScheme.outline;
    final statusIcon = rawStatusInfo.$1;
    final statusColor = isPast ? greyColor : rawStatusInfo.$2;
    final statusLabel = rawStatusInfo.$3;

    return AtryumCard(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child: event.coverImageUrl != null
                      ? Image.network(
                          ApiConfig.mediaUrl(event.coverImageUrl!),
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            color: Theme.of(
                              context,
                            ).colorScheme.surfaceContainerHighest,
                            child: const Icon(
                              Icons.image_not_supported_outlined,
                            ),
                          ),
                        )
                      : const AtryumCoverArt(
                          design: AtryumCoverDesign.sculptedRelief,
                          icon: Icons.play_circle_outline,
                          iconSize: 24,
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            event.title,
                            style: AtryumTypography.eventTitle(
                              15,
                            ).copyWith(color: isPast ? greyColor : null),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isPast) ...[
                          const SizedBox(width: 6),
                          const FinishedBadge(),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      reservation.targetName,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: greyColor),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (reservation.sessionDate != null) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 13,
                            color: greyColor,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _formatDate(reservation.sessionDate!),
                            style: Theme.of(
                              context,
                            ).textTheme.bodySmall?.copyWith(color: greyColor),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(statusIcon, size: 14, color: statusColor),
                        const SizedBox(width: 4),
                        Text(
                          statusLabel,
                          style: TextStyle(
                            color: statusColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_outlined,
                color: Theme.of(context).colorScheme.outline,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
