import 'package:flutter/material.dart';
import '../constants/atryum_typography.dart';
import 'atryum_card.dart';
import 'atryum_controls.dart';

import '../config/api_config.dart';
import '../constants/atryum_style.dart';
import '../models/event.dart';
import 'finished_badge.dart';

class EventMiniCard extends StatelessWidget {
  final Event event;
  final VoidCallback onTap;

  const EventMiniCard({super.key, required this.event, required this.onTap});

  static double height(BuildContext context) =>
      115 + MediaQuery.textScalerOf(context).scale(86);

  @override
  Widget build(BuildContext context) {
    final sessions = event.sessions;
    final date = sessions != null && sessions.isNotEmpty
        ? MaterialLocalizations.of(
            context,
          ).formatShortDate(sessions.first.startDatetime.toLocal())
        : null;
    final place = [
      event.city,
      event.country,
    ].where((text) => text.isNotEmpty).join(', ');
    final image = event.coverImageUrl;
    final lightCover = image == null && !AtryumStyle(context).dark;
    final foreground = lightCover
        ? (event.isPast ? AtryumStyle.graphite : AtryumStyle.black)
        : (event.isPast ? AtryumStyle.silver : AtryumStyle.white);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final width = (screenWidth * .405).clamp(150.0, 205.0);
    final outline = RoundedRectangleBorder(borderRadius: AtryumStyle.poster);
    final card = Material(
      color: AtryumStyle.graphite,
      shape: outline,
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (image != null)
            Image.network(
              ApiConfig.mediaUrl(image),
              fit: BoxFit.cover,
              cacheWidth: (width * MediaQuery.devicePixelRatioOf(context))
                  .ceil(),
              errorBuilder: (_, _, _) => const AtryumCover(
                icon: Icons.image_not_supported_outlined,
                adaptive: false,
              ),
            )
          else
            AtryumCover(
              icon: event.coverVideoUrl == null
                  ? null
                  : Icons.play_circle_outline,
            ),
          if (image != null)
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: atryumPhotoShade(finished: event.isPast),
              ),
            ),
          if (event.isSaved)
            Positioned(
              top: 10,
              right: 10,
              child: Icon(
                Icons.bookmark,
                semanticLabel: 'Guardado',
                color: lightCover ? AtryumStyle.black : AtryumStyle.white,
                shadows: lightCover ? null : const [Shadow(blurRadius: 5)],
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(13),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.title,
                  style: AtryumTypography.eventTitle(17)
                      .forScreen(context, weight: FontWeight.w700)
                      .copyWith(color: foreground),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (event.isPast) ...[
                  const SizedBox(height: 4),
                  const FinishedBadge(),
                ],
                if (date != null)
                  _detail(
                    context,
                    Icons.calendar_today_outlined,
                    date,
                    foreground,
                  ),
                if (place.isNotEmpty)
                  _detail(context, Icons.place_outlined, place, foreground),
              ],
            ),
          ),
          Material(
            color: Colors.transparent,
            child: InkWell(onTap: onTap),
          ),
        ],
      ),
    );
    return SizedBox(
      width: width,
      child: AtryumCardSurface(outline: outline, photo: true, child: card),
    );
  }

  Widget _detail(
    BuildContext context,
    IconData icon,
    String label,
    Color color,
  ) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: icon == Icons.calendar_today_outlined
                ? AtryumTypography.numeric(
                    context,
                    AtryumTypography.body(12)
                        .forScreen(context, weight: FontWeight.w500)
                        .copyWith(color: color),
                  )
                : AtryumTypography.body(12)
                      .forScreen(context, weight: FontWeight.w500)
                      .copyWith(color: color),
          ),
        ),
      ],
    ),
  );
}
