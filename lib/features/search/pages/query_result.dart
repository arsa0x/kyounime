import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kyounime/core/services/locator.dart';
import 'package:kyounime/core/widgets/anime_card.dart';
import 'package:kyounime/features/search/state/search_query_bloc.dart';
import 'package:kyounime_scraper/core/models/anime_source.dart';

class QueryResult extends StatelessWidget {
  const QueryResult({super.key, required this.query, required this.source});

  final String query;
  final AnimeSource source;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(query),
        leading: IconButton(
          icon: const Icon(LucideIcons.chevronLeft),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: BlocProvider(
        create: (context) =>
            SearchQueryBloc(locator())
              ..add(FetchQuery(query: query, source: source)),

        child: BlocBuilder<SearchQueryBloc, SearchQueryState>(
          builder: (context, state) {
            if (state is SearchQueryLoading) {
              return Center(child: CircularProgressIndicator());
            }
            if (state is SearchQueryError) {
              return Center(child: Text(state.message));
            }
            if (state is SearchQueryLoaded) {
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
