import "dart:io";

import "package:auto_route/auto_route.dart";
import "package:filesystem_picker/filesystem_picker.dart";
import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:local_journal/logger.dart";
import "package:local_journal/main.dart";
import "package:local_journal/models/journal.dart";
import "package:local_journal/providers/fs_setup.dart";
import "package:local_journal/providers/journals.dart";
import "package:local_journal/widgets/error_card.dart";
import "package:permission_handler/permission_handler.dart";
import "package:saf/saf.dart";

@RoutePage()
class FolderSelectionPage extends ConsumerWidget {
  final void Function(Journal)? onGranted;

  const FolderSelectionPage({super.key, this.onGranted});

  Future<void> _requestFolder(BuildContext context, WidgetRef ref) async {
    try {
      final saf = ref.read(safProvider);
      final SafDocumentFile? dir = await saf.pickDirectory();

      if (dir != null) {
        logger.i("Chosen uri: ${dir.uri}");
        final journal = Journal(driver: FsDriverType.safFs, locator: dir.uri);
        await ref.read(fsSetupProvider.notifier).addJournal(journal);
        if (onGranted != null) onGranted!(journal);
      }
    } catch (e) {
      logger.e("Error when getting a choosing a directory.");
    }
  }

  Future<void> _requestDirectAccess(BuildContext context, WidgetRef ref) async {
    final status = await Permission.manageExternalStorage.request();
    if (status.isGranted) {
      logger.i("MANAGE_EXTERNAL_STORAGE granted.");
      if (!context.mounted) return;
      final path = await Navigator.of(context).push<String>(
        MaterialPageRoute(
          builder: (context) => Scaffold(
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            body: SafeArea(
              child: FilesystemPicker(
                title: "Journal Location",
                pickText: "Choose Journal Location",
                fsType: FilesystemType.folder,
                rootDirectory: Directory("/storage/emulated/0"),
                onSelect: (path) => Navigator.of(context).pop(path),
              ),
            ),
          ),
        ),
      );
      logger.i("Chosen path: $path");
      if (path == null) return;

      final journal = Journal(driver: FsDriverType.directFs, locator: path);
      await ref.read(fsSetupProvider.notifier).addJournal(journal);
      if (onGranted != null) onGranted!(journal);
    } else if (status.isDenied) {
      logger.i("MANAGE_EXTERNAL_STORAGE was denied.");
      if (!context.mounted) return;
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text("Permission Denied"),
          content: const Text(
            "Requesting direct access to the file system failed. "
            "Please try again, or use SAF.",
          ),
          actions: [
            TextButton(
              onPressed: () => context.pop(),
              child: const Text("Okay"),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentJournals = ref.watch(journalsProvider);

    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.folder_shared,
                        size: 80,
                        color: Colors.blue,
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        "Folder Access Required",
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        "Please select a folder where your Markdown files are stored. "
                        "You may use either SAF, or permit access for the app to manage all files.",
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 32),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 16.0,
                        children: [
                          ElevatedButton(
                            onPressed: () => _requestFolder(context, ref),
                            child: const Text("Grant SAF access"),
                          ),
                          ElevatedButton(
                            onPressed: () => _requestDirectAccess(context, ref),
                            child: const Text("Grant direct access"),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(),
              Expanded(
                child: Column(
                  children: [
                    const SizedBox(height: 8.0),
                    const Text(
                      "Select an Existing Journal",
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    switch (currentJournals) {
                      AsyncData(value: final currentJournals)
                          when currentJournals.isNotEmpty =>
                        Flexible(
                          child: ListView(
                            shrinkWrap: true,
                            children: currentJournals
                                .map(
                                  (journal) => Card.outlined(
                                    clipBehavior: Clip.antiAlias,
                                    child: ListTile(
                                      leading: switch (journal.driver) {
                                        FsDriverType.safFs => Text("SAF"),
                                        FsDriverType.directFs => Text("Direct"),
                                      },
                                      title: Text(
                                        journal.locator,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                      onTap: () {
                                        ref
                                            .read(fsSetupProvider.notifier)
                                            .setCurrent(journal);
                                        if (onGranted != null) {
                                          onGranted!(journal);
                                        }
                                      },
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                      AsyncData() => Text("No journals found."),
                      AsyncLoading() => const CircularProgressIndicator(),
                      AsyncError(:final error, :final stackTrace) => ErrorCard(
                        error: error,
                        stackTrace: stackTrace,
                      ),
                    },
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
