import "package:collection/collection.dart";
import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:local_journal/models/journal.dart";
import "package:local_journal/providers/fs_setup.dart";
import "package:local_journal/providers/journals.dart";
import "package:local_journal/repositories/saf.dart";
import "package:mockito/annotations.dart";
import "package:mockito/mockito.dart";
import "package:local_journal/database.dart";
import "package:local_journal/main.dart";
import "package:local_journal/providers/entry_list.dart";
import "package:shared_preferences/shared_preferences.dart";

import "entry_list_test.mocks.dart";

Uri folderUri = Uri.parse("content://abcdefghijklmnopqrstuvwxyz");
JournalWithId journal = JournalWithId(
  locator: "content://abcdefghijklmnopqrstuvwxyz",
  driver: FsDriverType.safFs,
  id: 1,
);

@GenerateMocks(
  [],
  customMocks: [
    MockSpec<SafFs>(as: #MockSafFsClient),
    MockSpec<SharedPreferencesAsync>(as: #MockSharedPreferences),
  ],
)
void main() {
  test("test entryListProvider", () async {
    final safFsClient = MockSafFsClient();
    final prefsClient = MockSharedPreferences();
    // SharedPreferences.setMockInitialValues({});

    // when(safClient.list(folderUri.toString())).thenAnswer((_) async => []);
    when(prefsClient.getInt("current-journal-id"))
        .thenAnswer((_) async => null);
    when(safFsClient.listDirectory([])).thenAnswer((_) async => []);

    final container = ProviderContainer.test(
      overrides: [
        appDatabaseProvider.overrideWithValue(
          AppDatabase.forTesting(NativeDatabase.memory()),
        ),
        // safProvider.overrideWithValue(safClient),
        currentJournalProvider.overrideWithValue(journal),
        prefsProvider.overrideWithValue(prefsClient),
        fsProvider.overrideWithValue(((() async => safFsClient)())),
      ],
    );

    final entryListNotifier = container.read(
      entryListProvider(journal).notifier,
    );
    var entryList = await container.read(entryListProvider(journal).future);
    expect(
      entryList,
      [],
      reason: "entryListProvider should be empty if no data could be loaded.",
    );

    final dates = [
      DateTime(1970, 1, 1),
      DateTime(1970, 3, 2),
      DateTime(1970, 1, 5),
      DateTime(1970, 4, 1),
    ];

    for (var i = 0; i < dates.length; i++) {
      await entryListNotifier.addEntry(dates[i]);
    }

    entryList = await container.read(entryListProvider(journal).future);
    expect(
      entryList,
      dates.sorted().reversed.toList(),
      reason: "Dates in entryListProvider should be sorted.",
    );

    entryListNotifier.removeEntry(dates[0]);
    entryList = await container.read(entryListProvider(journal).future);
    expect(entryList, isNot(contains(dates[0])));
  });
}
