import 'package:kyounime_scraper/core/client/client.dart';
import 'package:kyounime_scraper/providers/animein.dart';

Future<void> main() async {
  final Animein animein = Animein(Client());
  final result = await animein.search("tsue to");
  final r = await animein.detail(result.first);
  await animein.episode(r.url);
}
