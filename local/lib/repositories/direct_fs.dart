import "package:drift/drift.dart";
import "package:local_journal/logger.dart";
import "package:local_journal/models/file.dart";
import "package:local_journal/repositories/fs.dart";
import "package:path/path.dart" as p;

import "dart:io";

class DirectFs extends Fs {
  final String rootPath;

  DirectFs({required this.rootPath});

  @override
  String toString() => "DirectFs at $rootPath";

  String _resolvePath(List<String> path) {
    return p.joinAll([rootPath, ...path]);
  }

  @override
  Future<void> writeFileString(
    List<String> path,
    String content,
    String mime,
  ) async {
    final file = File(_resolvePath(path));
    await file.create(recursive: true);
    await file.writeAsString(content);
  }

  @override
  Future<void> writeFileBytes(
    List<String> path,
    Uint8List bytes,
    String mime,
  ) async {
    final file = File(_resolvePath(path));
    await file.create(recursive: true);
    await file.writeAsBytes(bytes);
  }

  @override
  Future<String?> readFileString(List<String> path) async {
    final absolutePath = _resolvePath(path);
    final file = File(absolutePath);
    try {
      return await file.readAsString();
    } catch (err) {
      logger.w("Failed reading a file at $absolutePath.");
      return null;
    }
  }

  @override
  Future<Uint8List?> readFileBytes(List<String> path) async {
    final absolutePath = _resolvePath(path);
    final file = File(absolutePath);
    try {
      return await file.readAsBytes();
    } catch (err) {
      logger.w("Failed reading a file at $absolutePath.");
      return null;
    }
  }

  @override
  Future<void> deleteFile(List<String> path) async {
    final absolutePath = _resolvePath(path);
    final file = File(absolutePath);
    try {
      await file.delete();
    } on PathNotFoundException {
      logger.w("Tried to delete a non existent file at $absolutePath.");
    } catch (err) {
      logger.e("An error occured when deleting $absolutePath: $err");
    }
  }

  @override
  Future<void> copyLocalFile(
    String srcPath,
    List<String> destPath,
    String mime,
  ) async {
    final destAbsolutePath = _resolvePath(destPath);
    final srcFile = File(srcPath);
    await srcFile.copy(destAbsolutePath);
  }

  @override
  Future<List<FsFile>?> listDirectory(List<String> path) async {
    final absolutePath = _resolvePath(path);
    final directory = Directory(absolutePath);
    final files = await directory.list().toList();
    return files
        .map(
          (file) => FsFile(
            path: [...path, p.basename(file.path)],
            name: p.basename(file.path),
            isDir: file is Directory,
          ),
        )
        .toList();
  }

  @override
  Future<void> move(List<String> srcPath, List<String> destPath) async {
    final srcFile = File(_resolvePath(srcPath));
    final destRealPath = _resolvePath(destPath);

    final parentDirectory = Directory(p.dirname(destRealPath));
    await parentDirectory.create(recursive: true);

    await srcFile.rename(destRealPath);
  }
}
