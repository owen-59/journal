import "package:flutter/services.dart";
import "package:local_journal/providers/entry.dart";
import "package:local_journal/providers/image.dart";
import "package:riverpod_annotation/riverpod_annotation.dart";

part "entry_main_image.g.dart";

@Riverpod(dependencies: [EntryNotifier])
Future<Uint8List?> entryMainImage(
  Ref ref,
  DateTime dt,
  QualityLevel quality,
) async {
  final entry = await ref.watch(entryProvider(dt).future);
  final firstImage = entry.images.elementAtOrNull(0);
  if (firstImage == null) return null;

  return ref.watch(imageProvider(dt, firstImage, quality).future);
}
