import "dart:async";
import "dart:io";
import "dart:ui";

import "package:collection/collection.dart";
import "package:intl/intl.dart";
import "package:local_journal/database.dart";
import "package:local_journal/logger.dart";
import "package:local_journal/main.dart";
import "package:local_journal/providers/cache_entries.dart";
import "package:local_journal/providers/entry.dart";
import "package:local_journal/providers/fs_setup.dart";
import "package:local_journal/providers/journals.dart";
import "package:local_journal/utils/exif.dart";
import "package:local_journal/utils/path.dart";
import "package:local_journal/workers/update_stale_cache_task.dart";
import "package:riverpod_annotation/riverpod_annotation.dart";
import "package:path/path.dart" as path;

part "entry_list.g.dart";

@riverpod
class EntryList extends _$EntryList {
  var _state = <DateTime>[];

  @override
  Future<List<DateTime>> build(JournalWithId journal) async {
    await fullReload();
    return _state;
  }

  bool _isSameDatetime(DateTime a, DateTime b) {
    return a.year == b.year &&
        a.month == b.month &&
        a.day == b.day &&
        a.hour == b.hour &&
        a.minute == b.minute;
  }

  Future<void> addEntry(DateTime entryDt) async {
    removeEntry(entryDt, skipDbDelete: true);
    final index = lowerBound(
      _state,
      entryDt,
      compare: (a, b) => -a.compareTo(b),
    );
    final entriesCache = ref.read(cacheEntriesProvider);
    entriesCache.whenData((cachedEntries) {
      final matching = cachedEntries
          .where((cacheValue) => cacheValue.createdDate == entryDt)
          .toList();
      final lastChecked = matching.elementAtOrNull(0)?.lastCheckedAt;
      if (lastChecked == null ||
          DateTime.now().difference(lastChecked) > cacheTtl) {
        (() async {
          final fs = await ref.read(fsProvider);
          final entry = await ref
              .read(workerManagerProvider)
              .updateStaleEntry(
                UpdateStaleCachePayload(
                  dt: entryDt,
                  token: RootIsolateToken.instance!,
                  fs: fs,
                ),
              );
          if (entry != null) {
            final database = ref.read(appDatabaseProvider);
            final entryCacheData = cacheEntryFromEntry(entry, journal.id);
            database
                .into(database.entriesCache)
                .insertOnConflictUpdate(entryCacheData);
          }
        })();
      }
    });
    _state.insert(index, entryDt);
    state = AsyncData(_state);
  }

  void removeEntry(DateTime entryDt, {bool skipDbDelete = false}) {
    _state = _state
        .where((stateEntryDt) => !_isSameDatetime(entryDt, stateEntryDt))
        .toList();
    state = AsyncData(_state);
    if (!skipDbDelete) {
      final database = ref.read(appDatabaseProvider);

      (database.delete(
        database.entriesCache,
      )..where((t) => t.createdDate.isValue(entryDt))).go();
    }
  }

  Future<DateTime> newEntry({DateTime? requestDt}) async {
    var dt = (requestDt ?? DateTime.now()).copyWith(
      second: 0,
      millisecond: 0,
      microsecond: 0,
    );

    while (_state.any((entryDt) => entryDt.isAtSameMomentAs(dt))) {
      dt = dt.copyWith(minute: dt.minute + 1);
    }

    final fs = await ref.read(fsProvider);

    final path = pathFromDatetime(dt);
    await fs.writeFileString(path, "", "text/markdown");

    return dt;
  }

  Future<void> fullReload() async {
    final keepAliveLink = ref.keepAlive();
    try {
      final fs = await ref.read(fsProvider);
      logger.i("Doing expensive full entry reload, loading from $fs");

      final yearDirs = (await fs.listDirectory([]) ?? [])
          .where((file) => file.isDir && int.tryParse(file.name) != null)
          .toList()
          .sorted((a, b) => int.parse(b.name) - int.parse(a.name));

      for (final year in yearDirs) {
        final yearDt = DateFormat.y().tryParse(year.name);
        if (yearDt == null) {
          logger.w("Skipping ${year.name} because it is not a year.");
          continue;
        }

        final monthDirs = (await fs.listDirectory(year.path) ?? [])
            .where((file) => file.isDir && int.tryParse(file.name) != null)
            .toList()
            .sorted((a, b) => int.parse(b.name) - int.parse(a.name));

        for (final month in monthDirs) {
          final monthDt = DateFormat.M().tryParse(month.name);
          if (monthDt == null) continue;

          final dayDirs = (await fs.listDirectory(month.path) ?? [])
              .where((file) => file.isDir && int.tryParse(file.name) != null)
              .toList()
              .sorted((a, b) => int.parse(b.name) - int.parse(a.name));

          for (final day in dayDirs) {
            final dayDt = DateFormat.d().tryParse(day.name);
            if (dayDt == null) continue;

            final files = await fs.listDirectory(day.path) ?? [];
            for (final file in files) {
              if (file.name.length != 7) continue;

              final timeString = file.name.substring(0, 4);
              final time = DateFormat("HH:mm").tryParse(
                "${timeString.substring(0, 2)}:${timeString.substring(2)}",
              );
              if (time == null) continue;

              final datetime = yearDt.copyWith(
                month: monthDt.month,
                day: dayDt.day,
                hour: time.hour,
                minute: time.minute,
              );

              addEntry(datetime);
            }
          }
        }
      }
      await clearStaleEntries(_state);
      state = AsyncData(_state);
    } catch (err, trace) {
      state = AsyncError(err, trace);
      keepAliveLink.close();
    }
  }

  Future<DateTime> createEntryWithImage(File file) async {
    final bytes = await file.readAsBytes();

    final exifDt = await datetimeFromExif(bytes);
    final requestDt = exifDt ?? DateTime.now();

    final newEntryDt = await newEntry(requestDt: requestDt);
    final imageName = path.basenameWithoutExtension(file.path);
    final ext = path.extension(file.path);

    final entry = ref.read(entryProvider(newEntryDt).notifier);
    await entry.addImage(bytes, imageName, ext, null);
    await entry.writeWith();

    return newEntryDt;
  }

  Future<void> clearStaleEntries(List<DateTime> entries) async {
    final database = ref.read(appDatabaseProvider);

    await (database.delete(
      database.entriesCache,
    )..where((tbl) => tbl.createdDate.isNotIn(entries))).go();

    ref.invalidate(cacheEntriesProvider);
  }

  void reset() {
    logger.d("Resetting entry list.");
    _state = [];
    state = const AsyncLoading();
  }
}
