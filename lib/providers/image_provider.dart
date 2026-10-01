// import 'dart:typed_data';
//
// import 'package:flutter_riverpod/flutter_riverpod.dart';
// import 'package:kyounime/providers/client_provider.dart';
// import 'package:kyounime/widgets/image_network.dart';
//
// final imageLoaderProvider = Provider<ImageLoader>(
//   (ref) => ImageLoader(client: ref.watch(clientProvider)),
// );
//
// final imageProvider = FutureProvider.family<Uint8List, ImageRequest>(
//   (ref, req) => ref.watch(imageLoaderProvider).load(req),
// );
