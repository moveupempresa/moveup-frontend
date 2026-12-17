import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../models/event.dart';
import 'finished_badge.dart';

/// Compact poster-style event card for horizontally-scrolling category rows.
class EventMiniCard extends StatelessWidget {
  final Event event;
  final VoidCallback onTap;

  const EventMiniCard({super.key, required this.event, required this.onTap});

  @override
  Widget build(BuildContext context) {
    // Finished events keep their cover in color but the text turns grey -
    // see EventCard for the same treatment on the full-width list card.
    final isPast = event.isPast;
    final greyColor = Theme.of(context).colorScheme.outline;
    return SizedBox(
      width: 150,
      child: Card(
        clipBehavior: Clip.antiAlias,
        margin: EdgeInsets.zero,
        child: InkWell(
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 16 / 10,
                child: event.coverImageUrl != null
                    ? Image.network(
                        ApiConfig.mediaUrl(event.coverImageUrl!),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          color: Theme.of(
                            context,
                          ).colorScheme.surfaceContainerHighest,
                          child: const Icon(Icons.image_not_supported_outlined),
                        ),
                      )
                    : Container(
                        color: Theme.of(
                          context,
                        ).colorScheme.surfaceContainerHighest,
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.play_circle_outline,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: isPast ? greyColor : null,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (isPast) ...[
                      const SizedBox(height: 4),
                      const FinishedBadge(),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      [
                        event.city,
                        event.country,
                      ].where((s) => s.isNotEmpty).join(', '),
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: greyColor),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
