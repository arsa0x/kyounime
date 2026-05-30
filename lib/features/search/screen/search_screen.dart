import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/core/styles/colors.dart';
import 'package:kyounime/features/search/state/genres_cubit.dart';
import 'package:kyounime_scraper/core/models/anime_source.dart';
import 'package:kyounime_scraper/core/models/genre.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

part '../widgets/genre_chip.dart';

class SearchScreen extends StatelessWidget {
  const SearchScreen({super.key, required this.source});
  final AnimeSource source;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => GenresCubit()..getGenres(source),
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.all(18),
                child: Row(
                  spacing: 9,
                  children: [
                    IconButton(
                      onPressed: () => context.pop(),
                      icon: Icon(LucideIcons.chevronLeft),
                    ),
                    Expanded(
                      child: TextField(
                        style: const TextStyle(fontSize: 14),
                        onSubmitted: (value) => context.push(
                          "/search/query",
                          extra: (value, source),
                        ),
                        decoration: InputDecoration(
                          hintText: "Search...",
                          prefixIcon: const Icon(LucideIcons.search, size: 18),

                          filled: true,
                          fillColor: adaptiveColor(
                            context,
                            light: AppColors.lightSurface,
                            dark: AppColors.darkSurface,
                          ),

                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),

                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide.none,
                          ),

                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide.none,
                          ),

                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 0),
                  child: BlocBuilder<GenresCubit, List<Genre>>(
                    builder: (context, genres) => GridView.builder(
                      padding: EdgeInsets.symmetric(horizontal: 18),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                        childAspectRatio: 4 / 2,
                      ),
                      itemCount: genres.length,
                      itemBuilder: (context, index) => GenreChip(
                        label: genres[index].label,
                        onTap: () => context.push(
                          "/search/genre",
                          extra: (
                            genres[index].id,
                            genres[index].label,
                            source,
                          ),
                        ),
                      ),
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
