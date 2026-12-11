import 'package:kyounime/shared/widgets/adaptive_image.dart';
import 'package:kyounime/shared/widgets/skeleton.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

import 'package:material_ui/material_ui.dart';

class CompactCardSkeleton extends StatelessWidget {
  const CompactCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: 130,
      height: 190,
      decoration: BoxDecoration(
        border: Border.all(color: colors.outline, width: 1.2),
        borderRadius: BorderRadius.circular(10),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: skeleton(color: colors.surfaceContainerHighest),
      ),
    );
  }
}

class CompactCard extends StatelessWidget {
  final rust.ContentSummary content;
  final void Function() onTap;

  const CompactCard(this.content, {super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        width: 130,
        height: 190,
        decoration: BoxDecoration(
          border: Border.all(color: colors.outline, width: 1.2),
          borderRadius: BorderRadius.circular(10),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Stack(
            fit: StackFit.expand,
            children: [
              AdaptiveImage(
                source: NetworkSource(content.cover ?? ''),
                fit: BoxFit.cover,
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
