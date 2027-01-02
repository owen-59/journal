import "package:local_journal/main.dart";
import "package:local_journal/models/journal.dart";
import "package:permission_handler/permission_handler.dart";
import "package:riverpod_annotation/riverpod_annotation.dart";

part "fs_status.g.dart";

@Riverpod(keepAlive: true)
class FsStatus extends _$FsStatus {
  @override
  Future<bool> build(String locator, FsDriverType driver) async {
    switch (driver) {
      case FsDriverType.safFs:
        final saf = ref.watch(safProvider);
        final permissions = await saf.persistedPermissions();
        return permissions.any(
          (permission) => locator.startsWith(permission.uri),
        );
      case FsDriverType.directFs:
        final status = await Permission.manageExternalStorage.status;
        return status.isGranted;
    }
  }
}
