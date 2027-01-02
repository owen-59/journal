import "dart:convert";

import "package:drift/drift.dart";
import "package:local_journal/logger.dart";
import "package:local_journal/models/file.dart";
import "package:local_journal/repositories/fs.dart";
import "package:saf/saf.dart";
import "package:saf_stream/saf_stream.dart";

class SafFs extends Fs {
  final Saf saf;
  final SafStream safStream;
  final String rootFolder;

  SafFs({required this.saf, required this.safStream, required this.rootFolder});

  @override
  String toString() => "SafFs at $rootFolder";

  @override
  Future<void> writeFileString(
    List<String> path,
    String content,
    String mime,
  ) async {
    await writeFileBytes(path, utf8.encode(content), mime);
  }

  @override
  Future<void> writeFileBytes(
    List<String> path,
    Uint8List bytes,
    String mime,
  ) async {
    late final SafDocumentFile deepestDir;

    try {
      deepestDir = await saf.mkdirp(
        rootFolder,
        path.sublist(0, path.length - 1),
      );
    } catch (err) {
      logger.e("Error while getting the deepest directory: $err");
      rethrow;
    }

    try {
      final currentFile = await saf.child(deepestDir.uri, [path.last]);
      if (currentFile != null) {
        await saf.delete(currentFile.uri);
      }
    } catch (err) {
      logger.e("While running saf.child: $err");
      rethrow;
    }

    try {
      await safStream.writeFileBytes(
        deepestDir.uri,
        path.last,
        mime,
        bytes,
        overwrite: true,
        append: false,
      );
    } catch (err) {
      logger.e("While writing file: $err");
      rethrow;
    }
  }

  @override
  Future<String?> readFileString(List<String> path) async {
    final fileBytes = await readFileBytes(path);
    return fileBytes == null ? null : utf8.decode(fileBytes);
  }

  @override
  Future<Uint8List?> readFileBytes(List<String> path) async {
    final fileSafDocument = await saf.child(rootFolder, path);
    if (fileSafDocument == null) return null;

    try {
      return await safStream.readFileBytes(fileSafDocument.uri);
    } catch (err) {
      logger.w("Failed reading an entry at ${fileSafDocument.uri}.");
      return null;
    }
  }

  @override
  Future<void> deleteFile(List<String> path) async {
    final fileDoc = await saf.child(rootFolder, path);
    if (fileDoc == null) {
      logger.w("Tried to delete a non existent file at $path");
      return;
    }
    await saf.delete(fileDoc.uri);
  }

  @override
  Future<void> copyLocalFile(
    String srcPath,
    List<String> destPath,
    String mime,
  ) async {
    final deepestDir = await saf.mkdirp(
      rootFolder,
      destPath.sublist(0, destPath.length - 1),
    );
    await saf.pasteLocalFile(
      srcPath,
      deepestDir.uri,
      destPath.last,
      mime,
      overwrite: true,
    );
  }

  @override
  Future<List<FsFile>?> listDirectory(List<String> path) async {
    final uri = (await saf.child(rootFolder, path))?.uri;
    if (uri == null) {
      logger.w("Tried to list contents of a non-existent directory.");
      return null;
    }
    final files = await saf.list(uri);
    return files
        .map(
          (file) => FsFile(
            path: [...path, file.name],
            name: file.name,
            isDir: file.isDir,
          ),
        )
        .toList();
  }
}
