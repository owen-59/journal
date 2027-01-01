import "dart:typed_data";

import "package:local_journal/models/file.dart";

abstract class Fs {
  /// Writes a file at [path], with content [content]
  /// and mime type [mime].
  ///
  /// Wrapper over [writeFileBytes] that encodes [content] as utf8.
  Future<void> writeFileString(
    List<String> path,
    String content,
    String mime,
  );

  /// Writes a file at [path], with content [bytes]
  /// and mime type [mime].
  ///
  /// Creates parent directories as neccessary.
  Future<void> writeFileBytes(
    List<String> path,
    Uint8List bytes,
    String mime,
  );

  /// Reads a file at [path] as a [String].
  /// Returns `null` if there was an error reading the file.
  ///
  /// Wrapper around [readFileBytes] that decodes the bytes as utf8.
  Future<String?> readFileString(
    List<String> path,
  );

  /// Reads a file at [path] as a [Uint8List].
  /// Returns `null` if there was an error reading the file.
  Future<Uint8List?> readFileBytes(
    List<String> path,
  );

  /// Deletes a file at [path].
  /// If the file doesn't exist, no error is thrown, but is logged.
  Future<void> deleteFile(
    List<String> path
  );

  /// Copies a local file at [srcPath] to [destPath]
  /// with mime type [mime].
  /// Creates directories if neccessary.
  Future<void> copyLocalFile(
    String srcPath,
    List<String> destPath,
    String mime,
  );
  
  /// Lists the files in the directory at [path],
  /// returning `null` if the directory does not exist.
  Future<List<FsFile>?> listDirectory(
    List<String> path,
  );
}
