import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:local_journal/data_folder.dart";
import "package:local_journal/database.dart";
import "package:local_journal/main.dart";
import "package:local_journal/models/entry.dart";
import "package:local_journal/providers/entry.dart";
import "package:local_journal/widgets/entry_card.dart";
import "package:mockito/annotations.dart";

import "calendar_view_test.mocks.dart";

@GenerateMocks(
  [],
  customMocks: [MockSpec<AppDatabase>(as: #MockDatabaseClient)],
)
Future<void> _setupTests(WidgetTester tester, { Entry Function()? func}) async {
  tester.view.physicalSize = Size(400, 800);
  final dbClient = MockDatabaseClient();

  DataFolder().setFolder("FOLDER_URI");

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(dbClient),
        entryProvider.overrideWithBuild(
          (_, _) => func != null ? func() : Entry(
            body: "BODY",
            location: null,
            images: [],
            tags: ["TAG1", "TAG2"],
            datetime: DateTime(2026, 1),
          ),
        ),
      ],
      child: MaterialApp(home: EntryCard(entryDt: DateTime(2026, 1))),
    ),
  );

  await tester.pumpAndSettle();
}

void main() {
  group("EntryCard", () {
    testWidgets("Contains body", (tester) async {
      await _setupTests(tester);
      expect(find.text("BODY", findRichText: true), findsOne);
    });

    testWidgets("Contains correct subtitle", (tester) async {
      await _setupTests(tester);
      expect(find.text("00:00 Thu 01 January - TAG1, TAG2"), findsOne);
    });

    testWidgets("renders correctly.", (tester) async {
      await _setupTests(tester);
      await expectLater(
        find.byType(EntryCard),
        matchesGoldenFile("goldens/entry_card_default.png")
      );
    });

    testWidgets("renders error correctly", (tester) async {
      await _setupTests(tester, func: () => throw Exception("Couldn't load ${DateTime(2026, 1)}"));
      await expectLater(
        find.byType(EntryCard),
        matchesGoldenFile("goldens/entry_card_error.png")
      );
    });
  });
}
