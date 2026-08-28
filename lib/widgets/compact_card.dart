import 'package:flutter/material.dart';
import 'package:kyounime/core/extensions/source_kind_extension.dart';
import 'package:kyounime/core/extensions/string.dart';
import 'package:kyounime/core/models/anime.dart';
import 'package:kyounime/widgets/skeleton.dart';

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
        borderRadius: BorderRadius.circular(9),
        child: skeleton(color: colors.surfaceContainerHighest),
      ),
    );
  }
}

class CompactCard extends StatelessWidget {
  final AnimeSummary content;

  const CompactCard(this.content, {super.key});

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
        borderRadius: BorderRadius.circular(9),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              content.cover,
              fit: BoxFit.cover,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) {
                  return child;
                }

                return skeleton(
                  color: colors.surfaceContainerHighest,
                  child: Center(
                    child: CircularProgressIndicator(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                );
              },
              errorBuilder: (context, error, stackTrace) {
                return skeleton(
                  color: colors.surfaceContainerHighest,
                  child: Center(
                    child: Icon(
                      Icons.image_not_supported,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                );
              },
            ),

            Positioned(
              top: 4,
              right: 4,
              child: Container(
                padding: EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                decoration: BoxDecoration(
                  color: colors.primary,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  content.source.toValue().capitalize(),
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500),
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
    );
  }
}
