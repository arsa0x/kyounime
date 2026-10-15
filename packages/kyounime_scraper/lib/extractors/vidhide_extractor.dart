import 'package:dio/dio.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart';
import 'package:kyounime_scraper/kyounime_anime.dart';

class VidhideExtractor implements StreamVideoExtractor {
  final Dio _client;

  const VidhideExtractor({required this._client});

  @override
  Dio get client => _client;

  @override
  bool canHandle(VideoSourceModel videoSource) {
    final url = videoSource.url.toLowerCase();
    return url.contains('vidhide') ||
        url.contains('vidi') ||
        url.contains('streamhide') ||
        url.contains('earnvids');
  }

  String? _extractStreamUrl(Document document, String pageUrl) {
    String? stream = _findLinkInDocument(document);

    if (stream == null) {
      final unpackedScript = _getPackedScript(document);
      if (unpackedScript != null) {
        stream = _findLinkInText(unpackedScript);
      }
    }

    if (stream == null || stream.isEmpty) {
      return null;
    }

    return Uri.parse(pageUrl).resolve(stream).toString();
  }

  String? _findLinkInDocument(Document document) {
    for (final script in document.querySelectorAll('script')) {
      final found = _findLinkInText(script.text);
      if (found != null) return found;
    }
    return null;
  }

  String? _findLinkInText(String text) {
    for (final name in ['hls4', 'hls3', 'hls2']) {
      final pattern = RegExp(
        '["\']?${RegExp.escape(name)}["\']?\\s*:\\s*["\']([^"\']+)["\']',
      );
      final match = pattern.firstMatch(text);
      if (match != null) {
        return match.group(1);
      }
    }

    final filePattern = RegExp(
      "file\\s*:\\s*[\"']([^\"']+\\.m3u8[^\"']*)[\"']",
    );

    final fileMatch = filePattern.firstMatch(text);
    if (fileMatch != null) {
      return fileMatch.group(1);
    }

    return null;
  }

  String? _getPackedScript(Document document) {
    final scripts = document.querySelectorAll("script");

    for (final script in scripts) {
      String packedText = script.text.trim();

      RegExp packedRegex = RegExp(
        r"}\s*\('(.*)',\s*(\d+),\s*(\d+),\s*'(.*)'\.split",
      );
      RegExpMatch? match = packedRegex.firstMatch(packedText);

      if (match != null) {
        String p = match.group(1)!;
        int a = int.parse(match.group(2)!);
        int c = int.parse(match.group(3)!);
        List<String> k = match.group(4)!.split('|');

        return _unpackJavaScript(p, a, c, k);
      }
    }
    return null;
  }

  String _unpackJavaScript(String p, int a, int c, List<String> k) {
    String baseNString(int value, int base) {
      return value.toRadixString(base);
    }

    Map<String, String> dictionary = {};
    int index = c;

    while (index-- > 0) {
      String key = baseNString(index, a);
      String value = k[index];
      if (value.isNotEmpty) {
        dictionary[key] = value;
      } else {
        dictionary[key] = key;
      }
    }

    RegExp lookupPattern = RegExp(r'\b\w+\b');

    return p.replaceAllMapped(lookupPattern, (match) {
      String word = match.group(0)!;
      return dictionary.containsKey(word) ? dictionary[word]! : word;
    });
  }

  @override
  Future<VideoStreamModel> extractStream(VideoSourceModel videoSource) async {
    final response = await client.get(
      videoSource.url,
      options: Options(
        headers: {
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
          'Referer': 'https://otakudesu.blog',
        },
      ),
    );

    final document = parse(response.data.toString());
    final streamUrl = _extractStreamUrl(document, videoSource.url);

    if (streamUrl == null) {
      throw Exception(
        "Failed to resolve active HLS stream stream sources from target.",
      );
    }

    return VideoStreamModel(
      url: streamUrl,
      headers: {
        'Referer': videoSource.url,
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
        'Origin': Uri.parse(videoSource.url).origin,
      },
    );
  }
}
