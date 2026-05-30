import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:kyounime/core/styles/colors.dart';
import 'package:kyounime/core/widgets/layout.dart';
import 'package:kyounime_scraper/core/models/anime_source.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ExploreScreen extends StatelessWidget {
  const ExploreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sources = [
      ("Otakudesu", LucideIcons.tv, AnimeSource.otakudesu),
      ("Animein", LucideIcons.clapperboard, AnimeSource.animein),
    ];
    return Layout(
      withPadding: false,
      child: GridView.builder(
        padding: const EdgeInsets.all(18),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 14,
          mainAxisSpacing: 14,
          childAspectRatio: 1,
        ),
        itemCount: sources.length,
        itemBuilder: (context, index) {
          final (title, icon, source) = sources[index];

          return _SourceCard(
            title: title,
            icon: icon,
            onTap: () => context.push("search", extra: source),
          );
        },
      ),
    );
  }
}

/*
AspectRatio(
  aspectRatio: 1,
  child: ClipRRect(
    borderRadius: BorderRadius.circular(18),
    child: Image.asset(
      logoPath,
      fit: BoxFit.cover,
    ),
  ),
)
*/

class _SourceCard extends StatelessWidget {
  const _SourceCard({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final surface = adaptiveColor(
      context,
      light: AppColors.lightSurface,
      dark: AppColors.darkSurface,
    );

    final primary = adaptiveColor(
      context,
      light: AppColors.lightPrimary,
      dark: AppColors.darkPrimary,
    );

    return Material(
      color: surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 12,
            children: [
              Expanded(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(icon, size: 42, color: primary),
                  ),
                ),
              ),

              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
