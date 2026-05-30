import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kyounime/core/services/locator.dart';
import 'package:kyounime/core/widgets/anime_card.dart';
import 'package:kyounime/features/search/state/search_genre_bloc.dart';
import 'package:kyounime_scraper/core/models/anime_source.dart';

class GenreResult extends StatelessWidget {
  const GenreResult({
    super.key,
    required this.id,
    required this.label,
    required this.source,
  });

  final String id;
  final String label;
  final AnimeSource source;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(label),
        leading: IconButton(
          icon: const Icon(LucideIcons.chevronLeft),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: BlocProvider(
        create: (context) =>
            SearchGenreBloc(locator())..add(FetchGenre(id: id, source: source)),

        child: BlocBuilder<SearchGenreBloc, SearchGenreState>(
          builder: (context, state) {
            if (state is SearchGenreLoading) {
              return Center(child: CircularProgressIndicator());
            }
            if (state is SearchGenreError) {
              return Center(child: Text(state.message));
            }
            if (state is SearchGenreLoaded) {
              return GridView.builder(
                itemCount: state.items.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 9,
                  childAspectRatio: 0.62,
                ),
                padding: EdgeInsets.all(18),
                itemBuilder: (context, index) =>
                    AnimeCard(item: state.items[index]),
              );
            }

            return Text("no data");
          },
        ),
      ),
    );
  }
}
