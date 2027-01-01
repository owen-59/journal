import "package:flutter/services.dart";
import "package:isolate_kit/isolate_kit.dart";
import "package:local_journal/models/entry.dart";
import "package:local_journal/repositories/fs.dart";

class UpdateStaleCachePayload {
  final DateTime dt;
  final RootIsolateToken token;
  final Fs fs;

  UpdateStaleCachePayload({
    required this.dt,
    required this.token,
    required this.fs,
  });
}

class UpdateStaleCacheTask
    extends IsolateTask<UpdateStaleCachePayload, Entry?> {
  final UpdateStaleCachePayload data;
  UpdateStaleCacheTask(this.data);

  @override
  UpdateStaleCachePayload get command => (data);

  @override
  Map<String, dynamic> get payload => {"data": data};

  @override
  int get priority => TaskPriority.low;

  @override
  Future<Entry?> execute({
    void Function(TaskProgress)? sendProgress,
    CancellationToken? cancellationToken,
  }) async {
    BackgroundIsolateBinaryMessenger.ensureInitialized(data.token);
    final entry = Entry.read(data.fs, data.dt);
    return entry;
  }
}
