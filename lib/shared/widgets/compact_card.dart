import 'package:kyounime/shared/widgets/extension_image.dart';
import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:kyounime/shared/widgets/skeleton.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

import 'package:material_ui/material_ui.dart';

class CompactCardSkeleton extends StatelessWidget {
  const CompactCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 130,
      height: 190,
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.surface1, width: 1.2),
        borderRadius: BorderRadius.circular(10),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: skeleton(color: AppColors.base),
      ),
    );
  }
}

class CompactCard extends StatelessWidget {
  final rust.ContentSummary content;
  final String extensionId;
  final void Function() onTap;

  const CompactCard({
    super.key,
    required this.content,
    required this.onTap,
    required this.extensionId,
  });

  @override
  Widget build(BuildContext context) {
    final poster = content.poster ?? content.cover;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        width: 130,
        height: 190,
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.surface1, width: 1.2),
          borderRadius: BorderRadius.circular(10),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (poster != null && poster.isNotEmpty)
                ExtensionImage(extensionId: extensionId, url: poster)
              else
                const ColoredBox(
                  color: AppColors.mantle,
                  child: Center(
                    child: Icon(
                      Icons.image_not_supported_outlined,
                      size: 32,
                      color: AppColors.overlay1,
                    ),
                  ),
                ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 32, 10, 10),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Color(0xDD000000)],
                    ),
                  ),
                  child: Text(
                    content.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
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
