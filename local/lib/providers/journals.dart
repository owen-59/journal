import "package:local_journal/main.dart";
import "package:local_journal/models/journal.dart";
import "package:local_journal/providers/fs_status.dart";
import "package:riverpod_annotation/riverpod_annotation.dart";

part "journals.g.dart";

class JournalWithStatus extends JournalWithId {
  final bool isGranted;

  JournalWithStatus({
    required this.isGranted,
    required super.locator,
    required super.driver,
    required super.id,
  });
}

class JournalWithId extends Journal {
  final int id;

  JournalWithId({
    required this.id,
    required super.locator,
    required super.driver,
  });
}

@Riverpod(keepAlive: true)
class Journals extends _$Journals {
  @override
  Future<List<JournalWithStatus>> build() async {
    final db = ref.watch(appDatabaseProvider);
    final journals = await db.select(db.journalMetadata).get();

    final journalsWithStatus = await journals
        .map((journal) async {
          final status = await ref.watch(
            fsStatusProvider(journal.locator, journal.driver).future,
          );
          return JournalWithStatus(
            locator: journal.locator,
            driver: journal.driver,
            isGranted: status,
            id: journal.id,
          );
        })
        .toList()
        .wait;

    return journalsWithStatus;
  }
}
