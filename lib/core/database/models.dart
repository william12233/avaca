part of '../database.dart';

class ManagedImageStats {
  const ManagedImageStats({required this.fileCount, required this.totalBytes});

  final int fileCount;
  final int totalBytes;

  Map<String, int> toJson() => {
    'file_count': fileCount,
    'total_bytes': totalBytes,
  };
}

class ManagedFileCleanupReport {
  const ManagedFileCleanupReport({
    this.deleted = const [],
    this.missing = const [],
    this.deferred = const [],
    this.rejected = const [],
    this.emptyDirectoriesRemoved = const [],
    this.records = const [],
    this.deletedCount = 0,
    this.deletedBytes = 0,
    this.missingCount = 0,
    this.deferredCount = 0,
    this.rejectedCount = 0,
  });

  final List<String> deleted;
  final List<String> missing;
  final List<String> deferred;
  final List<String> rejected;
  final List<String> emptyDirectoriesRemoved;
  final List<ManagedFileCleanupRecord> records;
  final int deletedCount;
  final int deletedBytes;
  final int missingCount;
  final int deferredCount;
  final int rejectedCount;

  Map<String, Object?> toJson() => {
    'deleted': deleted,
    'missing': missing,
    'deferred': deferred,
    'rejected': rejected,
    'empty_directories_removed': emptyDirectoriesRemoved,
    'deleted_count': deletedCount,
    'deleted_bytes': deletedBytes,
    'missing_count': missingCount,
    'deferred_count': deferredCount,
    'rejected_count': rejectedCount,
    'records': records.map((record) => record.toJson()).toList(),
  };
}

class ManagedFileCleanupRecord {
  const ManagedFileCleanupRecord({
    required this.kind,
    required this.databaseStoredPath,
    required this.normalizedPath,
    required this.resolvedAbsolutePath,
    required this.managedRoot,
    required this.existsBefore,
    required this.databaseReferenceCount,
    required this.classifyResult,
    required this.deleteResult,
    required this.rejectionReason,
    required this.existsAfter,
    required this.bytesBefore,
  });

  final String kind;
  final String databaseStoredPath;
  final String? normalizedPath;
  final String? resolvedAbsolutePath;
  final String managedRoot;
  final bool existsBefore;
  final int databaseReferenceCount;
  final String classifyResult;
  final String deleteResult;
  final String? rejectionReason;
  final bool existsAfter;
  final int bytesBefore;

  Map<String, Object?> toJson() => {
    'kind': kind,
    'database_stored_path': databaseStoredPath,
    'normalized_path': normalizedPath,
    'resolved_absolute_path': resolvedAbsolutePath,
    'managed_root': managedRoot,
    'exists_before': existsBefore,
    'database_reference_count': databaseReferenceCount,
    'classify_result': classifyResult,
    'delete_result': deleteResult,
    'rejection_reason': rejectionReason,
    'exists_after': existsAfter,
    'bytes_before': bytesBefore,
  };
}

class DuplicateActressNameException implements Exception {
  const DuplicateActressNameException();
}

class ActressDeletionSnapshotWork {
  const ActressDeletionSnapshotWork({
    required this.workId,
    required this.cardImagePath,
    required this.detailImagePath,
    required this.actressReferenceCount,
  });

  final int workId;
  final String? cardImagePath;
  final String? detailImagePath;
  final int actressReferenceCount;

  Map<String, Object?> toJson() => {
    'work_id': workId,
    'card_image_path': cardImagePath,
    'detail_image_path': detailImagePath,
    'actress_reference_count': actressReferenceCount,
  };
}

class DatabaseMaintenanceReport {
  const DatabaseMaintenanceReport({
    required this.walCheckpointAttempted,
    required this.vacuumAttempted,
    required this.vacuumCompleted,
  });

  final bool walCheckpointAttempted;
  final bool vacuumAttempted;
  final bool vacuumCompleted;

  Map<String, bool> toJson() => {
    'wal_checkpoint_attempted': walCheckpointAttempted,
    'vacuum_attempted': vacuumAttempted,
    'vacuum_completed': vacuumCompleted,
  };
}

class ActressDeletionReport {
  const ActressDeletionReport({
    required this.databaseCommitted,
    required this.beforeTableCounts,
    required this.afterTableCounts,
    required this.beforeManagedImageStats,
    required this.afterManagedImageStats,
    required this.fileCleanup,
    required this.maintenance,
    required this.cacheEvictionPaths,
    this.actressId,
    this.actressImagePath,
    this.managedRoot = '',
    this.targetActressWorkCount = 0,
    this.snapshotWorks = const [],
    this.uiWorkIds = const [],
    this.deletedActressRows = 0,
    this.deletedActressWorkRows = 0,
    this.orphanWorkIds = const [],
    this.deletedWorkRows = 0,
    this.remainingActressCount = 0,
    this.remainingWorkCount = 0,
    this.remainingActressWorkCount = 0,
    this.pendingFileDeletionsBefore = const [],
    this.pendingFileDeletionsAfter = const [],
  });

  final bool databaseCommitted;
  final Map<String, int> beforeTableCounts;
  final Map<String, int> afterTableCounts;
  final ManagedImageStats beforeManagedImageStats;
  final ManagedImageStats afterManagedImageStats;
  final ManagedFileCleanupReport fileCleanup;
  final DatabaseMaintenanceReport maintenance;
  final List<String> cacheEvictionPaths;
  final int? actressId;
  final String? actressImagePath;
  final String managedRoot;
  final int targetActressWorkCount;
  final List<ActressDeletionSnapshotWork> snapshotWorks;
  final List<int> uiWorkIds;
  final int deletedActressRows;
  final int deletedActressWorkRows;
  final List<int> orphanWorkIds;
  final int deletedWorkRows;
  final int remainingActressCount;
  final int remainingWorkCount;
  final int remainingActressWorkCount;
  final List<String> pendingFileDeletionsBefore;
  final List<String> pendingFileDeletionsAfter;

  int get snapshotWorkCount => snapshotWorks.length;
  List<ManagedFileCleanupRecord> get fileRecords => fileCleanup.records;

  int get deletedBytes => fileCleanup.deletedBytes;

  Map<String, Object?> toJson() => {
    'database_committed': databaseCommitted,
    'actress_id': actressId,
    'actress_img_path': actressImagePath,
    'tables': {'before': beforeTableCounts, 'after': afterTableCounts},
    'database_before': {
      'actress_count': beforeTableCounts['actresses'] ?? 0,
      'work_count': beforeTableCounts['works'] ?? 0,
      'actress_work_count': beforeTableCounts['actress_works'] ?? 0,
      'target_actress_work_count': targetActressWorkCount,
    },
    'snapshot_work_count': snapshotWorkCount,
    'snapshot_works': snapshotWorks.map((work) => work.toJson()).toList(),
    'ui_work_ids': uiWorkIds,
    'transaction': {
      'deleted_actress_rows': deletedActressRows,
      'deleted_actress_work_rows': deletedActressWorkRows,
      'orphan_work_ids': orphanWorkIds,
      'deleted_work_rows': deletedWorkRows,
      'remaining_actress_count': remainingActressCount,
      'remaining_work_count': remainingWorkCount,
      'remaining_actress_work_count': remainingActressWorkCount,
      'database_committed': databaseCommitted,
    },
    'managed_images': {
      'managed_root': managedRoot,
      'before': beforeManagedImageStats.toJson(),
      'after': afterManagedImageStats.toJson(),
      'files_before': beforeManagedImageStats.fileCount,
      'bytes_before': beforeManagedImageStats.totalBytes,
      'deleted_count': fileCleanup.deletedCount,
      'deleted_bytes': deletedBytes,
      'missing_count': fileCleanup.missingCount,
      'deferred_count': fileCleanup.deferredCount,
      'rejected_count': fileCleanup.rejectedCount,
      'files_after': afterManagedImageStats.fileCount,
      'bytes_after': afterManagedImageStats.totalBytes,
    },
    'files': fileRecords.map((record) => record.toJson()).toList(),
    'pending_file_deletions': {
      'before': pendingFileDeletionsBefore,
      'after': pendingFileDeletionsAfter,
    },
    'file_cleanup': fileCleanup.toJson(),
    'maintenance': maintenance.toJson(),
  };
}

/// Auditable result of deleting works globally from the local database.
///
/// A work is shared by zero or more actresses through [actress_works].  The
/// deletion operation removes the selected work rows and every relation in a
/// single transaction, then performs managed-image cleanup after commit.
class WorkDeletionReport {
  const WorkDeletionReport({
    required this.databaseCommitted,
    required this.requestedWorkIds,
    required this.deletedWorkIds,
    required this.deletedWorkRows,
    required this.deletedActressWorkRows,
    required this.fileCleanup,
    required this.cacheEvictionPaths,
    required this.pendingFileDeletionsBefore,
    required this.pendingFileDeletionsAfter,
  });

  final bool databaseCommitted;
  final List<int> requestedWorkIds;
  final List<int> deletedWorkIds;
  final int deletedWorkRows;
  final int deletedActressWorkRows;
  final ManagedFileCleanupReport fileCleanup;
  final List<String> cacheEvictionPaths;
  final List<String> pendingFileDeletionsBefore;
  final List<String> pendingFileDeletionsAfter;

  Map<String, Object?> toJson() => {
    'database_committed': databaseCommitted,
    'requested_work_ids': requestedWorkIds,
    'deleted_work_ids': deletedWorkIds,
    'deleted_work_rows': deletedWorkRows,
    'deleted_actress_work_rows': deletedActressWorkRows,
    'cache_eviction_paths': cacheEvictionPaths,
    'pending_file_deletions': {
      'before': pendingFileDeletionsBefore,
      'after': pendingFileDeletionsAfter,
    },
    'file_cleanup': fileCleanup.toJson(),
  };
}
