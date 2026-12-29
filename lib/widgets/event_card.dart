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

  const EventCard({
    super.key,
    required this.event,
    required this.onTap,
    this.onOwnerTap,
    this.showSaveButton = false,
    this.isSavingToggle = false,
    this.onToggleSave,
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
