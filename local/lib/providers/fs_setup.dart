import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:local_journal/database.dart";
import "package:local_journal/logger.dart";
import "package:local_journal/main.dart";
import "package:local_journal/models/journal.dart";
import "package:local_journal/providers/entry_list.dart";
import "package:local_journal/providers/journals.dart";
import "package:local_journal/repositories/direct_fs.dart";
import "package:local_journal/repositories/fs.dart";
import "package:local_journal/repositories/saf.dart";
import "package:riverpod_annotation/riverpod_annotation.dart";
import "package:shared_preferences/shared_preferences.dart";

part "fs_setup.g.dart";

@Riverpod(keepAlive: true)
class FsSetup extends _$FsSetup {
  JournalWithId? currentJournal;

  @override
  Future<Fs?> build() async {
    final db = ref.watch(appDatabaseProvider);
    final prefs = SharedPreferencesAsync();

    final journals = await db.select(db.journalMetadata).get();
    if (journals.isEmpty) return null;

    final id = await prefs.getInt("current-journal-id");
    final current = id != null
        ? journals.firstWhere((journal) => journal.id == id)
        : null;

    final journal = current ?? journals.first;
    currentJournal = JournalWithId(
      locator: journal.locator,
      driver: journal.driver,
      id: journal.id,
    );
    final driver = journal.driver == FsDriverType.safFs
        ? _createSafFs(journal.locator)
        : DirectFs(rootPath: journal.locator);

    return driver;
  }

  SafFs _createSafFs(String uri) {
    final saf = ref.watch(safProvider);
    final safStream = ref.watch(safStreamProvider);
    return SafFs(saf: saf, safStream: safStream, rootFolder: uri);
  }

  Future<int> addJournal(Journal journal) async {
    final db = ref.read(appDatabaseProvider);
    final id = await db
        .into(db.journalMetadata)
        .insert(
          JournalMetadataCompanion.insert(
            locator: journal.locator,
            driver: journal.driver,
          ),
        );
    ref.invalidate(journalsProvider);

    setCurrent(
      JournalWithId(driver: journal.driver, locator: journal.locator, id: id),
    );
    return id;
  }

  void setCurrent(JournalWithId journal) {
    final fs = switch (journal.driver) {
      FsDriverType.safFs => _createSafFs(journal.locator),
      FsDriverType.directFs => DirectFs(rootPath: journal.locator),
    };
    state = AsyncData(fs);
    if (currentJournal != null) {
      ref.read(entryListProvider(currentJournal!).notifier).reset();
    }
    currentJournal = journal;
    ref.invalidate(entryListProvider);
    ref.invalidate(currentJournalProvider);
    final prefs = SharedPreferencesAsync();
    prefs.setInt("current-journal-id", journal.id);
  }
}

final fsProvider = Provider<Future<Fs>>((Ref ref) async {
  final fs = await ref.watch(fsSetupProvider.future);
  if (fs != null) return fs;
  logger.e("Attempted to access fs before fs was setup.");
  throw Exception("Attempted to access fs before fs was setup.");
});

final currentJournalProvider = Provider<JournalWithId>((Ref ref) {
  final currentJournal = ref.read(fsSetupProvider.notifier).currentJournal;
  if (currentJournal != null) {
    return currentJournal;
  }
  logger.e("Attempted to access journal before journal was setup.");
  throw Exception("Attempted to access journal before journal was setup.");
});
