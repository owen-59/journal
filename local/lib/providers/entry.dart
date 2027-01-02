import "dart:typed_data";

import "package:local_journal/database.dart";
import "package:local_journal/models/entry.dart";
import "package:local_journal/logger.dart";
import "package:local_journal/main.dart";
import "package:local_journal/providers/entry_list.dart";
import "package:local_journal/providers/fs_setup.dart";
import "package:local_journal/utils/path.dart";
import "package:local_journal/utils/location.dart";
import "package:riverpod_annotation/riverpod_annotation.dart";

part "entry.g.dart";

@Riverpod(dependencies: [])
class EntryNotifier extends _$EntryNotifier {
  @override
  Future<Entry> build(DateTime dt) async {
    logger.d("Loading entry $dt");
    final database = ref.watch(appDatabaseProvider);
    final fs = await ref.watch(fsProvider);
    final journal = ref.watch(currentJournalProvider);

    final path = pathFromDatetime(dt);
    final content = await fs.readFileString(path);

    if (content == null) {
      logger.w("Couldn't load $dt.");
      throw Exception("Couldn't load $dt.");
    }

    final entry = await Entry.read(fs, dt);
    if (entry != null) {
      database
          .into(database.entriesCache)
          .insertOnConflictUpdate(cacheEntryFromEntry(entry, journal.id));
      return entry;
    }

    throw Exception("Entry not found.");
  }

  Future<Entry> writeWith({
    String? body,
    DateTime? datetime,
    List<String>? tags,
    Location? location,
    List<String>? images,
  }) async {
    final current = state.asData?.value;
    final database = ref.watch(appDatabaseProvider);
    final fs = await ref.watch(fsProvider);
    if (current == null) {
      logger.w("Tried to update entry when the entry provider was busy.");
      throw Exception("Tried to update entry when the provider was busy.");
    }

    final keepAliveLink = ref.keepAlive();

    try {
      final newEntry = await current.copyWith(
        fs,
        body: body,
        datetime: datetime,
        tags: tags,
        location: location,
        images: images,
      );
      final journal = ref.read(currentJournalProvider);

      if (newEntry.datetime != current.datetime) {
        await current.delete(fs);
        ref
            .read(entryListProvider(journal).notifier)
            .removeEntry(current.datetime);
      }
      await newEntry.write(fs);
      ref.read(entryListProvider(journal).notifier).addEntry(newEntry.datetime);
      database
          .into(database.entriesCache)
          .insertOnConflictUpdate(cacheEntryFromEntry(newEntry, journal.id));
      state = AsyncData(newEntry);
      return newEntry;
    } finally {
      keepAliveLink.close();
    }
  }

  Future<void> delete() async {
    final journal = ref.read(currentJournalProvider);
    final current = state.asData?.value;
    final fs = await ref.read(fsProvider);
    if (current == null) {
      logger.w("Tried to update entry when the entry provider was busy.");
      throw Exception("Tried to update entry when the provider was busy.");
    }
    await current.delete(fs);
    ref.read(entryListProvider(journal).notifier).removeEntry(current.datetime);
  }

  Future<Entry> addImage(
    Uint8List bytes,
    String name,
    String ext,
    DateTime? imageDt,
  ) async {
    final keepAliveLink = ref.keepAlive();

    try {
      final fs = await ref.read(fsProvider);
      final current = await future;

      final imgName = name + ext;
      final entryPath = pathFromDatetime(imageDt ?? current.datetime);
      final imagePath = [
        ...entryPath.sublist(0, entryPath.length - 1),
        imgName,
      ];

      await fs.writeFileBytes(imagePath, bytes, "image/$ext");

      final newEntry = await current.copyWith(
        fs,
        datetime: imageDt ?? current.datetime,
        images: [...current.images, imgName],
        imagesToSkipMoving: [imgName],
      );

      if (imageDt != null) {
        await current.delete(fs, skipDeleteImages: true);
        await newEntry.write(fs);
        ref.invalidateSelf();
      } else {
        state = AsyncData(newEntry);
      }
      return newEntry;
    } finally {
      keepAliveLink.close();
    }
  }

  Future<void> renameImage(String oldName, String newName) async {
    final keepAliveLink = ref.keepAlive();

    try {
      final current = await future;
      final fs = await ref.read(fsProvider);

      final entryDir = parentPathFromDatetime(current.datetime);
      await fs.move([...entryDir, oldName], [...entryDir, newName]);

      final newImages = current.images
          .map((imageName) => imageName == oldName ? newName : imageName)
          .toList();
      await writeWith(images: newImages);
    } finally {
      keepAliveLink.close();
    }
  }

  Future<void> removeImage(String name) async {
    final fs = await ref.read(fsProvider);
    final current = state.asData?.value;
    if (current == null) {
      logger.w("Tried to add image when the entry provider was busy.");
      throw Exception("Tried to update entry when the provider was busy.");
    }

    final newEntry = await current.removeImage(fs, name);
    state = AsyncData(newEntry);
  }
}
