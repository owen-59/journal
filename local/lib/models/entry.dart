import "dart:typed_data";

import "package:flutter/material.dart";
import "package:local_journal/repositories/fs.dart";
import "package:local_journal/utils/date.dart";
import "package:local_journal/utils/location.dart";
import "package:local_journal/utils/yaml.dart";
import "package:local_journal/logger.dart";
import "package:local_journal/utils/file.dart";
import "package:local_journal/utils/frontmatter.dart";
import "package:yaml/yaml.dart";

class Entry implements Comparable<Entry> {
  final String body;
  final DateTime datetime;
  final List<String> tags;
  final List<String> images;
  final Location? location;

  Entry({
    required this.body,
    required this.datetime,
    required this.tags,
    required this.images,
    required this.location,
  });

  @override
  int compareTo(Entry other) {
    return datetime.compareTo(other.datetime);
  }

  Future<void> _moveImages(
    Fs fs,
    List<String> images,
    DateTime oldDatetime,
    DateTime newDatetime,
    List<String> imagesToSkipMoving,
  ) async {
    final oldEntryDirPath = parentPathFromDatetime(oldDatetime);
    final newEntryDirPath = parentPathFromDatetime(newDatetime);

    for (final image in images) {
      if (imagesToSkipMoving.contains(image)) continue;
      final oldImagePath = [...oldEntryDirPath, image];
      final newImagePath = [...newEntryDirPath, image];

      logger.d("moving image $image from $oldImagePath to $newImagePath");

      final imageBytes = await fs.readFileBytes(oldImagePath);
      if (imageBytes == null) {
        logger.w("Couldn't find image at $oldImagePath when moving it.");
        continue;
      }

      await fs.writeFileBytes(
        newImagePath,
        imageBytes,
        "image/xyz",
      );
      await fs.deleteFile(oldImagePath);
    }
  }

  Future<Entry> copyWith(
    Fs fs, {
    String? body,
    DateTime? datetime,
    List<String>? tags,
    List<String>? images,
    Location? location,
    List<String> imagesToSkipMoving = const [],
  }) async {
    final isSameDay = DateUtils.isSameDay(
      datetime?.roundToNearestMinute() ?? this.datetime,
      this.datetime,
    );
    if (!isSameDay) {
      final newImages = images ?? this.images;
      logger.w(
        "moving images because ${datetime ?? this.datetime}!=${this.datetime}",
      );
      await _moveImages(
        fs,
        newImages,
        this.datetime,
        datetime ?? this.datetime,
        imagesToSkipMoving,
      );
    }

    return Entry(
      body: body ?? this.body,
      datetime: datetime ?? this.datetime,
      tags: tags ?? this.tags,
      images: images ?? this.images,
      location: location ?? this.location,
    );
  }

  Future<void> write(Fs fs) async {
    final path = pathFromDatetime(datetime);

    final Map<String, dynamic> yamlData = {"tags": tags, "images": images};

    if (location != null) {
      yamlData["location"] = [location!.latitude, location!.longitude];
      if (location!.name != null) {
        yamlData["place_name"] = location!.name;
      }
      if (location!.displayName != null) {
        yamlData["address"] = location!.displayName;
      }
    }

    final content = addMdFrontmatter(body, yamlData);

    await fs.writeFileString(
      path,
      content,
      "text/markdown",
    );
  }

  Future<void> delete(Fs fs, {bool skipDeleteImages = false}) async {
    final path = pathFromDatetime(datetime);
    final folderPath = parentPathFromDatetime(datetime);
    await fs.deleteFile(path);
    if (!skipDeleteImages) {
      for (final image in images) {
        final imagePath = [...folderPath, image];
        await fs.deleteFile(imagePath);
      }
    }
  }

  Future<Entry> removeImage(
    Fs fs,
    String name,
  ) async {
    final entryPath = pathFromDatetime(datetime);
    final imagePath = [...entryPath.sublist(0, entryPath.length - 1), name];

    logger.d("Deleting image at path $imagePath");

    await fs.deleteFile(imagePath);

    final newImages = images.where((image) => image != name).toList();

    return copyWith(fs, images: newImages);
  }

  static Future<Entry?> read(
    Fs fs,
    DateTime datetime,
  ) async {
    final path = pathFromDatetime(datetime);
    final content = await fs.readFileString(path);
    if (content == null) return null;

    return Entry.fromContent(content, datetime);
  }

  static Entry fromContent(String fileContent, DateTime datetime) {
    final (body, frontmatter) = parseMdFrontmatter(fileContent);
    final tags = dynamicYamlToList<String>(frontmatter?["tags"] ?? YamlList());
    final images = dynamicYamlToList<String>(
      frontmatter?["images"] ?? YamlList(),
    );
    final location = frontmatter != null ? locationFromYaml(frontmatter) : null;

    return Entry(
      body: body,
      datetime: datetime,
      tags: tags,
      images: images,
      location: location,
    );
  }
}
