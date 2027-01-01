import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:local_journal/logger.dart";
import "package:local_journal/main.dart";
import "package:local_journal/repositories/fs.dart";
import "package:local_journal/repositories/saf.dart";
import "package:riverpod_annotation/riverpod_annotation.dart";
import "package:shared_preferences/shared_preferences.dart";

part "fs_setup.g.dart";

@Riverpod(keepAlive: true)
class FsSetup extends _$FsSetup {
  @override
  Future<Fs?> build() async {
    logger.d("Checking file system permissions.");
    final prefs = SharedPreferencesAsync();
    final saf = ref.watch(safProvider);
    final String? cachedUri = await prefs.getString("saf_authorised_uri");

    final permissions = await saf.persistedPermissions();
    if (permissions.isEmpty) return null;
    final matchingPermissions = permissions
        .where((permission) => cachedUri?.startsWith(permission.uri) ?? false)
        .toList();
    if (matchingPermissions.isNotEmpty) {
      final uri = matchingPermissions[0].uri;
      final fs = _createFs(uri);
      return fs;
    }
    logger.w(
      "Permissions was not empty, but no permissions matched $cachedUri: $permissions",
    );

    return null;
  }

  SafFs _createFs(String uri) {
    final saf = ref.watch(safProvider);
    final safStream = ref.watch(safStreamProvider);
    return SafFs(saf: saf, safStream: safStream, rootFolder: uri);
  }

  Future<void> setUri(String uri) async {
    final prefs = SharedPreferencesAsync();
    prefs.setString("saf_authorised_uri", uri);
    final fs = _createFs(uri);
    state = AsyncData(fs);
  }
}

final fsProvider = Provider<Future<Fs>>((Ref ref) async {
  final fs = await ref.watch(fsSetupProvider.future);
  if (fs != null) return fs;
  logger.e("Attempted to access fs before fs was setup.");
  throw Exception("Attempted to access fs before fs was setup.");
});
