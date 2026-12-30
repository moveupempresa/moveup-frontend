import 'package:flutter/material.dart';
import '../constants/atryum_typography.dart';
import 'atryum_card.dart';
import 'atryum_controls.dart';

import '../config/api_config.dart';
import '../models/event.dart';
import 'finished_badge.dart';

class EventCard extends StatelessWidget {
  final Event event;
  final VoidCallback onTap;
  final VoidCallback? onOwnerTap;
  // Replaces the trailing chevron with an active bookmark button for
  // contexts that only ever show saved events (e.g. "Guardados"), so the
  // user can unsave directly from the list instead of opening the event.
  final bool showSaveButton;
  final bool isSavingToggle;
  final VoidCallback? onToggleSave;
  // Only meaningful (and only ever passed) for the organizer's own events -
  // pendingRequestsCount is per-pack data nobody else should see a badge for.
  final bool showPendingApprovalBadge;

  const EventCard({
    super.key,
    required this.event,
    required this.onTap,
    this.onOwnerTap,
    this.showSaveButton = false,
    this.isSavingToggle = false,
    this.onToggleSave,
    this.showPendingApprovalBadge = false,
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

  String _eventDate() {
    final sessions = event.sessions;
    if (sessions != null && sessions.isNotEmpty) {
      final dt = sessions.first.startDatetime.toLocal();
      return '${dt.day} ${_months[dt.month - 1]}. ${dt.year}';
    }
    final dt = event.createdAt.toLocal();
    return '${dt.day} ${_months[dt.month - 1]}. ${dt.year}';
  }

  Widget _buildThumbnail(BuildContext context) {
    final imageUrl = event.coverImageUrl;
    return imageUrl != null
        ? Image.network(
            ApiConfig.mediaUrl(imageUrl),
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const AtryumCover(
              icon: Icons.image_not_supported_outlined,
              adaptive: false,
            ),
          )
        : AtryumCover(
            icon: event.coverVideoUrl == null
                ? null
                : Icons.play_circle_outline,
          );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    // Finished events keep their cover in color but everything else (text,
    // icons, status pills) turns grey, so the history stays browsable while
    // reading at a glance as "over" next to the still-active events.
    final isPast = event.isPast;
    final greyColor = colorScheme.outline;
    final organizerColor = isPast ? greyColor : colorScheme.primary;
    final pendingApprovalCount = showPendingApprovalBadge
        ? (event.packs ?? []).fold<int>(
            0,
            (sum, p) => sum + p.pendingRequestsCount,
          )
        : 0;
    return AtryumCard(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: [
            SizedBox(width: 90, height: 90, child: _buildThumbnail(context)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          event.title,
                          style: AtryumTypography.eventTitle(15)
                              .forScreen(context, weight: FontWeight.w700)
                              .copyWith(color: isPast ? greyColor : null),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isPast) ...[
                        const SizedBox(width: 6),
                        const FinishedBadge(),
                      ],
                    ],
                  ),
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
                        _eventDate(),
                        style: AtryumTypography.numeric(
                          context,
                          Theme.of(
                            context,
                          ).textTheme.bodySmall?.copyWith(color: greyColor),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(Icons.place_outlined, size: 13, color: greyColor),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          [
                            event.city,
                            event.country,
                          ].where((s) => s.isNotEmpty).join(', '),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.forScreen(context, weight: FontWeight.w500)
                              .copyWith(color: greyColor),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  if (pendingApprovalCount > 0) ...[
                    const SizedBox(height: 4),
                    _PendingApprovalBadge(
                      count: pendingApprovalCount,
                      isPast: isPast,
                      greyColor: greyColor,
                    ),
                  ],
                  if (event.organizerName.isNotEmpty && onOwnerTap != null) ...[
                    const SizedBox(height: 2),
                    InkWell(
                      onTap: onOwnerTap,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.person_outline,
                            size: 13,
                            color: organizerColor,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              event.organizerName,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: organizerColor,
                                    fontWeight: FontWeight.w600,
                                  )
                                  .forScreen(context, weight: FontWeight.w500),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (showSaveButton)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: isSavingToggle
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : IconButton(
                        icon: Icon(
                          Icons.bookmark,
                          color: isPast ? greyColor : colorScheme.primary,
                        ),
                        tooltip: 'Desguardar',
                        onPressed: onToggleSave,
                      ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Icon(
                  Icons.chevron_right_outlined,
                  color: isPast ? greyColor : null,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Lets an organizer spot, from the events list alone, which events have
/// signup requests still waiting on them - without opening each one.
class _PendingApprovalBadge extends StatelessWidget {
  final int count;
  // A finished event keeps the badge's information but drops into the same
  // grey treatment as the rest of the card, instead of competing with it.
  final bool isPast;
  final Color greyColor;

  const _PendingApprovalBadge({
    required this.count,
    required this.isPast,
    required this.greyColor,
  });

  @override
  Widget build(BuildContext context) {
    final color = isPast ? greyColor : Colors.deepPurple.shade300;
    return Tooltip(
      message: count == 1
          ? 'Hay 1 solicitud pendiente de aprobación'
          : 'Hay $count solicitudes pendientes de aprobación',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.priority_high, size: 12, color: color),
            const SizedBox(width: 4),
            Text(
              count == 1
                  ? '1 solicitud pendiente'
                  : '$count solicitudes pendientes',
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
