import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/core/extensions/content_failure.dart';
import 'package:kyounime/features/content/controllers/content_entry_controller.dart';
import 'package:kyounime/features/content/data/media_gateway.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

void main() {
  group('ContentEntryController', () {
    late _FakeGateway gateway;
    late ContentEntryController controller;

    setUp(() {
      gateway = _FakeGateway();
      controller = ContentEntryController(
        extensionId: 'alpha',
        contentId: 'frieren',
        episodeId: 'ep-1',
        gateway: gateway,
      );
    });

    tearDown(() => controller.dispose());

    test('loads media sources for the requested episode', () async {
      await controller.initialize();

      expect(gateway.sourceRequests, ['ep-1']);
      expect(controller.sources.value.single.url, 'https://embed.example/e/1');
      expect(controller.error.value, isNull);
      expect(controller.isLoading.value, isFalse);
    });

    test('resolves a selected source into a playable stream', () async {
      await controller.initialize();
      final source = controller.sources.value.single;

      final resolved = await controller.resolveSource(source);

      expect(gateway.resolveRequests, ['https://embed.example/e/1']);
      expect(resolved?.url, 'https://cdn.example/resolved.m3u8');
      expect(resolved?.headers['referer'], 'https://embed.example/');
      expect(controller.resolveError.value, isNull);
      expect(controller.isResolving.value, isFalse);
    });

    test('a failed resolve can be retried', () async {
      await controller.initialize();
      final source = controller.sources.value.single;
      gateway.resolveError = StateError('no stream');

      expect(await controller.resolveSource(source), isNull);
      expect(controller.resolveError.value, isA<ContentFailure>());
      expect(controller.isResolving.value, isFalse);

      gateway.resolveError = null;
      expect(await controller.resolveSource(source), isNotNull);
      expect(controller.resolveError.value, isNull);
    });

    test('reports media source loading errors', () async {
      gateway.sourceError = StateError('Media extraction failed');

      await controller.initialize();

      expect(controller.sources.value, isEmpty);
      expect(controller.error.value, isA<ContentFailure>());
      expect(controller.isLoading.value, isFalse);
    });

    test('rejects extensions without media capability', () async {
      gateway.installed = [
        _extension(capabilities: const [rust.CapabilityKind.details]),
      ];

      await controller.initialize();

      expect(gateway.sourceRequests, isEmpty);
      expect(controller.error.value, isA<ContentFailure>());
      expect(
        (controller.error.value! as ContentFailure).category,
        ContentFailureCategory.extension,
      );
    });

    test('reports an empty source list', () async {
      gateway.sources = [];

      await controller.initialize();

      expect(controller.sources.value, isEmpty);
      expect(controller.error.value, isA<ContentFailure>());
    });

    test('ignores an older source lookup that completes last', () async {
      final older = Completer<List<rust.MediaSource>>();
      final newer = Completer<List<rust.MediaSource>>();
      gateway.pendingSources.addAll([older, newer]);

      final olderRequest = controller.initialize();
      // Let the first request pass listExtensions() and enter fetchSources().
      await Future<void>.delayed(Duration.zero);
      final newerRequest = controller.initialize();

      await Future<void>.delayed(Duration.zero);
      newer.complete([
        const rust.MediaSource(
          url: 'https://embed.example/new',
          label: 'New',
          headers: {},
        ),
      ]);
      await newerRequest;
      older.complete([
        const rust.MediaSource(
          url: 'https://embed.example/old',
          label: 'Old',
          headers: {},
        ),
      ]);
      await olderRequest;

      expect(controller.sources.value.single.url, 'https://embed.example/new');
      expect(controller.isLoading.value, isFalse);
      expect(controller.error.value, isNull);
    });

    test('cancel invalidates a pending source lookup', () async {
      final pending = Completer<List<rust.ExtensionInfo>>();
      gateway.extensionsCompleter = pending;

      final request = controller.initialize();
      controller.cancelPendingRequest();
      pending.complete([_extension()]);
      await request;

      expect(gateway.sourceRequests, isEmpty);
      expect(controller.isLoading.value, isFalse);
      expect(controller.sources.value, isEmpty);
    });

    test('dispose prevents a pending source lookup from continuing', () async {
      final pending = Completer<List<rust.ExtensionInfo>>();
      gateway.extensionsCompleter = pending;

      final request = controller.initialize();
      controller.dispose();
      pending.complete([_extension()]);
      await request;

      expect(gateway.sourceRequests, isEmpty);
    });

    test('cancel invalidates an in-flight media resolve', () async {
      await controller.initialize();
      final pending = Completer<rust.ResolvedMedia>();
      gateway.resolveCompleter = pending;

      final request = controller.resolveSource(controller.sources.value.single);
      controller.cancelPendingRequest();
      pending.complete(_resolved());

      expect(await request, isNull);
      expect(controller.isResolving.value, isFalse);
      expect(controller.resolveError.value, isNull);
    });

    test('dispose invalidates an in-flight media resolve', () async {
      await controller.initialize();
      final pending = Completer<rust.ResolvedMedia>();
      gateway.resolveCompleter = pending;

      final request = controller.resolveSource(controller.sources.value.single);
      controller.dispose();
      pending.complete(_resolved());
      expect(await request, isNull);
    });
  });
}

rust.ExtensionInfo _extension({
  List<rust.CapabilityKind> capabilities = const [
    rust.CapabilityKind.details,
    rust.CapabilityKind.media,
  ],
}) => rust.ExtensionInfo(
  id: 'alpha',
  name: 'Alpha',
  version: '1.0.0',
  contentKinds: const [rust.ContentKind.anime],
  capabilities: capabilities,
  allowedOrigins: const [],
);

rust.ResolvedMedia _resolved() => const rust.ResolvedMedia(
  url: 'https://cdn.example/resolved.m3u8',
  label: '1080p',
  headers: {'referer': 'https://embed.example/'},
  format: rust.MediaFormat.hls,
);

final class _FakeGateway implements MediaGateway {
  List<rust.ExtensionInfo> installed = [_extension()];
  Object? sourceError;
  Object? resolveError;
  Completer<List<rust.ExtensionInfo>>? extensionsCompleter;
  final List<Completer<List<rust.MediaSource>>> pendingSources = [];
  Completer<rust.ResolvedMedia>? resolveCompleter;
  List<rust.MediaSource> sources = const [
    rust.MediaSource(
      url: 'https://embed.example/e/1',
      label: '1080p',
      headers: {},
    ),
  ];
  final List<String> sourceRequests = [];
  final List<String> resolveRequests = [];

  @override
  Future<List<rust.ExtensionInfo>> listExtensions() async {
    final completer = extensionsCompleter;
    if (completer != null) return completer.future;
    return installed;
  }

  @override
  Future<List<rust.MediaSource>> fetchSources({
    required String extensionId,
    required String contentId,
    required String episodeId,
  }) async {
    sourceRequests.add(episodeId);
    if (sourceError case final error?) throw error;
    if (pendingSources.isNotEmpty) return pendingSources.removeAt(0).future;
    return sources;
  }

  @override
  Future<rust.ResolvedMedia> resolveMedia({
    required String extensionId,
    required rust.MediaSource source,
  }) async {
    resolveRequests.add(source.url);
    if (resolveError case final error?) throw error;
    final completer = resolveCompleter;
    if (completer != null) return completer.future;
    return _resolved();
  }
}
