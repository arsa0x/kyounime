part of '../screen/detail_screen.dart';

class AnimeImage extends StatelessWidget {
  const AnimeImage({super.key, required this.source, required this.url});

  final String url;
  final AnimeSource source;

  static Widget skeleton() {
    return Skeleton(height: 0, width: 0, radius: 0);
  }

  @override
  Widget build(BuildContext context) {
    switch (source) {
      case AnimeSource.otakudesu:
        return CachedNetworkImage(
          imageUrl: url,
          fit: BoxFit.cover,
          httpHeaders: otakudesuHeaders,
          placeholder: (_, _) => const Skeleton(radius: 0),
          errorBuilder: (_, _, _) => const Skeleton(
            radius: 0,
            child: Center(child: Icon(LucideIcons.imageOff)),
          ),
        );
      case AnimeSource.animein:
        return Image.network(
          url,
          fit: BoxFit.cover,
          headers: animeinHeaders,
          loadingBuilder: (_, child, progress) {
            if (progress == null) return child;
            return const Skeleton(radius: 0);
          },
          errorBuilder: (_, _, _) => const Skeleton(
            radius: 0,
            child: Center(child: Icon(LucideIcons.imageOff)),
          ),
        );
      case AnimeSource.nekopoi:
        return Container();
    }
  }
}
