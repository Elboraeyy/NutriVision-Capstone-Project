import 'package:nutrivision_capstone_project/features/profile/data/datasources/account_data_remote_data_source.dart';

/// Records account data deletions and serves a fixed export.
class FakeAccountDataRemote implements AccountDataRemoteDataSource {
  final List<String> deleted = [];

  /// When true, deleting fails like an offline device.
  bool failDeletes = false;

  Map<String, Object?> export = const {};

  @override
  Future<void> deleteAll(String uid) async {
    if (failDeletes) throw StateError('unavailable');
    deleted.add(uid);
  }

  final List<String> clearedLogs = [];

  @override
  Future<void> deleteLogs(String uid) async {
    if (failDeletes) throw StateError('unavailable');
    clearedLogs.add(uid);
  }

  @override
  Future<Map<String, Object?>> exportAll(String uid) async => export;
}
