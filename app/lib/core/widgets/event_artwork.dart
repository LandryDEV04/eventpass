import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Associe une image thématique générée à chaque type d'événement ou de club.
String eventImageAsset(String title, {String? clubName}) {
  final t = '$title ${clubName ?? ''}'.toLowerCase();
  if (t.contains('concert') ||
      t.contains('musique') ||
      t.contains('spectacle') ||
      t.contains('art') ||
      t.contains('culture')) {
    return 'assets/images/event_concert.jpg';
  }
  if (t.contains('hack') ||
      t.contains('info') ||
      t.contains('code') ||
      t.contains('numérique')) {
    return 'assets/images/event_tech.jpg';
  }
  if (t.contains('foot') ||
      t.contains('sport') ||
      t.contains('tournoi') ||
      t.contains('match')) {
    return 'assets/images/event_sport.jpg';
  }
  if (t.contains('conférence') ||
      t.contains('atelier') ||
      t.contains('cv') ||
      t.contains('entre') ||
      t.contains('talk')) {
    return 'assets/images/event_conference.jpg';
  }
  return 'assets/images/event_campus.jpg';
}

class EventCoverImage extends StatelessWidget {
  const EventCoverImage({
    super.key,
    required this.title,
    this.clubName,
    this.width,
    this.height,
    this.borderRadius = BorderRadius.zero,
    this.darken = false,
  });

  final String title;
  final String? clubName;
  final double? width;
  final double? height;
  final BorderRadiusGeometry borderRadius;
  final bool darken;

  @override
  Widget build(BuildContext context) {
    final asset = eventImageAsset(title, clubName: clubName);
    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              asset,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                decoration: const BoxDecoration(
                  gradient: AppColors.headerGradient,
                ),
                child: const Icon(Icons.event, color: Colors.white70),
              ),
            ),
            if (darken)
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.25),
                      Colors.black.withValues(alpha: 0.65),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
