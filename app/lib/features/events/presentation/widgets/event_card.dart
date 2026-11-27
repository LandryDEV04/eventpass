import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/event_artwork.dart';
import '../../../../core/widgets/gradient_header.dart';
import '../../domain/entities/event.dart';

class EventCard extends StatelessWidget {
  const EventCard({
    super.key,
    required this.event,
    this.clubName,
    this.onTap,
  });

  final Event event;
  final String? clubName;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final String badgeText;
    final Color badgeBg;
    final Color badgeFg;

    if (event.isCancelled) {
      badgeText = 'Annulé';
      badgeBg = AppColors.dangerRed.withValues(alpha: 0.12);
      badgeFg = AppColors.dangerRed;
    } else if (event.isFull) {
      badgeText = 'Complet';
      badgeBg = AppColors.warningAmber.withValues(alpha: 0.14);
      badgeFg = AppColors.warningAmber;
    } else if (event.isUnlimited) {
      badgeText = 'Places illimitées';
      badgeBg = AppColors.successGreen.withValues(alpha: 0.12);
      badgeFg = AppColors.successGreen;
    } else {
      badgeText = '${event.seatsLeft} places';
      badgeBg = AppColors.primaryPurple.withValues(alpha: 0.12);
      badgeFg = AppColors.primaryPurple;
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              EventCoverImage(
                title: event.title,
                clubName: clubName,
                width: 68,
                height: 68,
                borderRadius: BorderRadius.circular(14),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (clubName != null && clubName!.isNotEmpty)
                      Text(
                        clubName!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.primaryPurple,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    Text(
                      event.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.calendar_today_outlined,
                            size: 13, color: AppColors.textMuted),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            formatEventDate(event.startsAt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.textMuted),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined,
                            size: 13, color: AppColors.textMuted),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            event.location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.textMuted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    color: badgeFg,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
