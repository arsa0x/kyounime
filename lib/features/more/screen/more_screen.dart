import 'package:flutter/material.dart';
import 'package:kyounime/core/styles/colors.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import "package:gap/gap.dart";

part "../widgets/section_title.dart";
part "../widgets/more_tile.dart";

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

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

    return SafeArea(
      child: ListView(
        padding: EdgeInsets.all(18),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: primary.withValues(alpha: .15),
                  child: Icon(LucideIcons.user, color: primary),
                ),

                const SizedBox(width: 14),

                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Anime Enjoyer",
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        "Track your favorite anime",
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const Gap(24),

          SectionTitle("Preferences"),

          const Gap(12),

          MoreTile(
            icon: LucideIcons.settings,
            title: "Settings",
            subtitle: "Theme, playback and preferences",
            onTap: () {},
          ),

          const Gap(12),

          MoreTile(
            icon: LucideIcons.palette,
            title: "Appearance",
            subtitle: "Customize app theme",
            onTap: () {},
          ),

          const Gap(12),

          MoreTile(
            icon: LucideIcons.bell,
            title: "Notifications",
            subtitle: "Manage update notifications",
            onTap: () {},
          ),

          const Gap(24),

          SectionTitle("Support"),

          const Gap(12),

          MoreTile(
            icon: LucideIcons.circleHelp,
            title: "Help Center",
            subtitle: "FAQ and support",
            onTap: () {},
          ),

          const Gap(12),

          MoreTile(
            icon: LucideIcons.messageCircle,
            title: "Feedback",
            subtitle: "Tell us what you think",
            onTap: () {},
          ),

          const Gap(12),

          MoreTile(
            icon: LucideIcons.star,
            title: "Rate App",
            subtitle: "Support the project",
            onTap: () {},
          ),

          const Gap(24),

          SectionTitle("About"),

          const Gap(12),

          MoreTile(
            icon: LucideIcons.info,
            title: "About Kyounime",
            subtitle: "Application information",
            onTap: () {},
          ),
          const Gap(12),

          MoreTile(
            icon: LucideIcons.fileText,
            title: "Privacy Policy",
            subtitle: "Read privacy policy",
            onTap: () {},
          ),
          const Gap(12),

          MoreTile(
            icon: LucideIcons.scrollText,
            title: "Terms of Service",
            subtitle: "Terms and conditions",
            onTap: () {},
          ),

          const SizedBox(height: 24),

          Center(
            child: Text(
              "Kyounime v1.0.0",
              style: TextStyle(
                color: adaptiveColor(
                  context,
                  light: AppColors.lightSubtle,
                  dark: AppColors.darkSubtle,
                ),
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
