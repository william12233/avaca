part of '../database.dart';

extension _DatabaseSchema on AppDatabase {
  Future<void> _createBaseTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS actresses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        img_path TEXT,
        birth_date TEXT,
        modified_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
      )
    ''');
  }

  // 確保收藏資料表存在，並補齊舊資料庫可能缺少的欄位。
  Future<void> _migrateActressesTable(Database db) async {
    await _createBaseTable(db);

    final columns = await _getTableColumns(db, 'actresses');

    if (!columns.contains('main_type')) {
      await db.execute(
        "ALTER TABLE actresses ADD COLUMN main_type TEXT DEFAULT ''",
      );
    }

    if (!columns.contains('tags')) {
      await db.execute("ALTER TABLE actresses ADD COLUMN tags TEXT DEFAULT ''");
    }

    if (!columns.contains('memo')) {
      await db.execute("ALTER TABLE actresses ADD COLUMN memo TEXT DEFAULT ''");
    }

    if (!columns.contains('height')) {
      await db.execute(
        "ALTER TABLE actresses ADD COLUMN height TEXT DEFAULT ''",
      );
    }

    if (!columns.contains('weight')) {
      await db.execute(
        "ALTER TABLE actresses ADD COLUMN weight TEXT DEFAULT ''",
      );
    }

    if (!columns.contains('bwh')) {
      await db.execute("ALTER TABLE actresses ADD COLUMN bwh TEXT DEFAULT ''");
    }

    if (!columns.contains('cup')) {
      await db.execute("ALTER TABLE actresses ADD COLUMN cup TEXT DEFAULT ''");
    }

    if (!columns.contains('modified_at')) {
      await db.execute(
        'ALTER TABLE actresses ADD COLUMN modified_at TIMESTAMP DEFAULT NULL',
      );
      await db.execute(
        'UPDATE actresses SET modified_at = CURRENT_TIMESTAMP WHERE modified_at IS NULL',
      );
    }

    if (!columns.contains('birth_date')) {
      await db.execute(
        'ALTER TABLE actresses ADD COLUMN birth_date TEXT DEFAULT NULL',
      );
    }

    if (!columns.contains('tracking_enabled')) {
      // Per-actress opt-out for the batch new-work check (retired
      // performers). Default ON for existing and new actresses.
      await db.execute(
        'ALTER TABLE actresses ADD COLUMN tracking_enabled '
        'INTEGER NOT NULL DEFAULT 1',
      );
    }

    const ratingColumns = {
      'rating_face',
      'rating_chest',
      'rating_body',
      'rating_charm',
    };
    for (final column in ratingColumns) {
      if (!columns.contains(column)) {
        await db.execute('ALTER TABLE actresses ADD COLUMN $column INTEGER');
      }
    }
  }

  // 讀取指定資料表目前擁有的欄位名稱。
  Future<Set<String>> _getTableColumns(Database db, String tableName) async {
    final tableInfo = await db.rawQuery('PRAGMA table_info($tableName)');

    return tableInfo
        .map((column) => column['name']?.toString())
        .whereType<String>()
        .toSet();
  }

  // 建立作品資料與女優、作品多對多關聯。
  Future<void> _createWorksTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS works (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        code TEXT NOT NULL COLLATE NOCASE UNIQUE,
        title TEXT NOT NULL,
        release_date TEXT,
        duration_minutes INTEGER,
        studio TEXT,
        publisher TEXT,
        series TEXT,
        card_image_path TEXT,
        detail_image_path TEXT,
        is_stored INTEGER NOT NULL DEFAULT 0,
        storage_cracked INTEGER NOT NULL DEFAULT 0,
        storage_original INTEGER NOT NULL DEFAULT 0,
        storage_subtitles INTEGER NOT NULL DEFAULT 0,
        storage_quality TEXT,
        storage_frame_rate INTEGER,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        modified_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
      )
    ''');
    final columns = await _getTableColumns(db, 'works');
    final storageOptionsNeedMigration =
        !columns.contains('storage_cracked') ||
        !columns.contains('storage_original') ||
        !columns.contains('storage_subtitles');
    if (!columns.contains('is_stored')) {
      await db.execute(
        'ALTER TABLE works ADD COLUMN is_stored INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (!columns.contains('storage_cracked')) {
      await db.execute(
        'ALTER TABLE works ADD COLUMN storage_cracked INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (!columns.contains('storage_original')) {
      await db.execute(
        'ALTER TABLE works ADD COLUMN storage_original INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (!columns.contains('storage_subtitles')) {
      await db.execute(
        'ALTER TABLE works ADD COLUMN storage_subtitles INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (!columns.contains('storage_quality')) {
      await db.execute('ALTER TABLE works ADD COLUMN storage_quality TEXT');
    }
    if (!columns.contains('storage_frame_rate')) {
      await db.execute(
        'ALTER TABLE works ADD COLUMN storage_frame_rate INTEGER',
      );
    }
    if (storageOptionsNeedMigration) {
      await db.execute('''
        UPDATE works
        SET is_stored = 0,
            storage_cracked = 0,
            storage_original = 0,
            storage_subtitles = 0,
            storage_quality = NULL,
            storage_frame_rate = NULL
      ''');
    }
    await db.execute('''
      CREATE TABLE IF NOT EXISTS actress_works (
        actress_id INTEGER NOT NULL,
        work_id INTEGER NOT NULL,
        PRIMARY KEY (actress_id, work_id),
        FOREIGN KEY (actress_id) REFERENCES actresses(id) ON DELETE CASCADE,
        FOREIGN KEY (work_id) REFERENCES works(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS work_performers (
        work_id INTEGER NOT NULL,
        source TEXT NOT NULL,
        name TEXT NOT NULL COLLATE NOCASE,
        source_uri TEXT,
        PRIMARY KEY (work_id, source, name),
        FOREIGN KEY (work_id) REFERENCES works(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS actress_aliases (
        actress_id INTEGER NOT NULL,
        alias TEXT NOT NULL COLLATE NOCASE,
        PRIMARY KEY (actress_id, alias),
        FOREIGN KEY (actress_id) REFERENCES actresses(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS actress_catalog_profiles (
        source TEXT NOT NULL,
        external_id TEXT NOT NULL,
        actress_id INTEGER NOT NULL REFERENCES actresses(id) ON DELETE CASCADE,
        name TEXT NOT NULL,
        PRIMARY KEY (source, external_id),
        UNIQUE (actress_id, source)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS unidentified_works (
        work_id INTEGER PRIMARY KEY REFERENCES works(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_actress_aliases_actress '
      'ON actress_aliases(actress_id, alias COLLATE NOCASE)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_actress_works_work '
      'ON actress_works(work_id)',
    );
    await db.execute('''
      CREATE TABLE IF NOT EXISTS pending_file_deletions (
        path TEXT PRIMARY KEY
      )
    ''');
  }

  // Operational tables are additive and idempotent so existing version-1
  // databases receive the same schema on open without rewriting user data.
  Future<void> _createOperationalTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS work_field_provenance (
        work_id INTEGER NOT NULL,
        field TEXT NOT NULL,
        source TEXT NOT NULL,
        source_uri TEXT,
        observed_at TEXT,
        updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (work_id, field),
        FOREIGN KEY (work_id) REFERENCES works(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_work_field_provenance_source '
      'ON work_field_provenance(source, field)',
    );
    await db.execute('''
      CREATE TABLE IF NOT EXISTS scrape_jobs (
        id TEXT PRIMARY KEY,
        actress_id INTEGER NOT NULL,
        actress_name_snapshot TEXT NOT NULL,
        state TEXT NOT NULL,
        phase TEXT NOT NULL,
        options_snapshot TEXT NOT NULL,
        source_settings_snapshot TEXT NOT NULL,
        catalog_scope TEXT NOT NULL DEFAULT '',
        rules_version_snapshot TEXT NOT NULL,
        rules_snapshot TEXT NOT NULL,
        retry_target_codes TEXT NOT NULL DEFAULT '[]',
        discovered_count INTEGER NOT NULL DEFAULT 0,
        raw_discovered_count INTEGER NOT NULL DEFAULT 0,
        duplicate_count INTEGER NOT NULL DEFAULT 0,
        detail_completed_count INTEGER NOT NULL DEFAULT 0,
        detail_total_count INTEGER NOT NULL DEFAULT 0,
        processed_count INTEGER NOT NULL DEFAULT 0,
        saved_count INTEGER NOT NULL DEFAULT 0,
        excluded_count INTEGER NOT NULL DEFAULT 0,
        failed_count INTEGER NOT NULL DEFAULT 0,
        review_count INTEGER NOT NULL DEFAULT 0,
        supplemental_evidence_completed_count INTEGER NOT NULL DEFAULT 0,
        supplemental_evidence_total_count INTEGER NOT NULL DEFAULT 0,
        image_failure_count INTEGER NOT NULL DEFAULT 0,
        attempt_count INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        started_at TEXT,
        updated_at TEXT NOT NULL,
        finished_at TEXT,
        last_error TEXT,
        FOREIGN KEY (actress_id) REFERENCES actresses(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_scrape_jobs_actress_state '
      'ON scrape_jobs(actress_id, state, updated_at DESC)',
    );
    final scrapeJobColumns = await _getTableColumns(db, 'scrape_jobs');
    for (final column in const {
      'raw_discovered_count': 'INTEGER NOT NULL DEFAULT 0',
      'duplicate_count': 'INTEGER NOT NULL DEFAULT 0',
      'detail_completed_count': 'INTEGER NOT NULL DEFAULT 0',
      'detail_total_count': 'INTEGER NOT NULL DEFAULT 0',
      'review_count': 'INTEGER NOT NULL DEFAULT 0',
      'catalog_scope': "TEXT NOT NULL DEFAULT ''",
      'supplemental_evidence_completed_count': 'INTEGER NOT NULL DEFAULT 0',
      'supplemental_evidence_total_count': 'INTEGER NOT NULL DEFAULT 0',
    }.entries) {
      if (!scrapeJobColumns.contains(column.key)) {
        await db.execute(
          'ALTER TABLE scrape_jobs ADD COLUMN ${column.key} ${column.value}',
        );
      }
    }
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_scrape_jobs_state_updated '
      'ON scrape_jobs(state, updated_at DESC)',
    );
    await db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS idx_scrape_jobs_active_scope
      ON scrape_jobs(actress_id, catalog_scope)
      WHERE state IN ('queued', 'running', 'paused', 'waiting_for_verification')
    ''');
    await db.execute(
      'DROP INDEX IF EXISTS idx_scrape_jobs_one_active_per_actress',
    );
    await db.execute('''
      CREATE TABLE IF NOT EXISTS scrape_job_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        job_id TEXT NOT NULL,
        canonical_code TEXT NOT NULL,
        observed_raw_code TEXT,
        state TEXT NOT NULL,
        stage TEXT,
        attempt_count INTEGER NOT NULL DEFAULT 0,
        last_error TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        UNIQUE(job_id, canonical_code),
        FOREIGN KEY (job_id) REFERENCES scrape_jobs(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_scrape_job_items_job_state '
      'ON scrape_job_items(job_id, state, updated_at DESC)',
    );
    await db.execute('''
      CREATE TABLE IF NOT EXISTS scrape_job_source_progress (
        job_id TEXT NOT NULL,
        source TEXT NOT NULL,
        phase TEXT NOT NULL,
        current_value INTEGER NOT NULL DEFAULT 0,
        total_value INTEGER NOT NULL DEFAULT 0,
        total_known INTEGER NOT NULL DEFAULT 0,
        work_code TEXT,
        discovered_count INTEGER NOT NULL DEFAULT 0,
        state TEXT,
        last_error TEXT,
        updated_at TEXT NOT NULL,
        PRIMARY KEY (job_id, source),
        FOREIGN KEY (job_id) REFERENCES scrape_jobs(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS scrape_job_events (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        job_id TEXT NOT NULL,
        item_id INTEGER,
        canonical_code TEXT,
        source TEXT,
        severity TEXT NOT NULL,
        stage TEXT NOT NULL,
        message TEXT NOT NULL,
        metadata_json TEXT NOT NULL DEFAULT '{}',
        created_at TEXT NOT NULL,
        FOREIGN KEY (job_id) REFERENCES scrape_jobs(id) ON DELETE CASCADE,
        FOREIGN KEY (item_id) REFERENCES scrape_job_items(id) ON DELETE SET NULL
      )
    ''');
    final sourceProgressColumns = await _getTableColumns(
      db,
      'scrape_job_source_progress',
    );
    if (!sourceProgressColumns.contains('discovered_count')) {
      await db.execute(
        'ALTER TABLE scrape_job_source_progress '
        'ADD COLUMN discovered_count INTEGER NOT NULL DEFAULT 0',
      );
    }
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_scrape_job_events_job_time '
      'ON scrape_job_events(job_id, created_at DESC, id DESC)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_scrape_job_events_source_severity '
      'ON scrape_job_events(source, severity, created_at DESC)',
    );
    await _createTrackingTables(db);
  }

  // Manual new-work tracking state. Additive and idempotent like the other
  // operational tables. Inbox rows cascade with their actress/work, while
  // ignores intentionally reference only (actress, code) so a dismissed
  // work stays dismissed even after the work itself is deleted.
  Future<void> _createTrackingTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS tracking_batches (
        id TEXT PRIMARY KEY,
        state TEXT NOT NULL,
        scope TEXT NOT NULL DEFAULT 'all',
        total_count INTEGER NOT NULL DEFAULT 0,
        excluded_count INTEGER NOT NULL DEFAULT 0,
        found_count INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        started_at TEXT,
        updated_at TEXT NOT NULL,
        finished_at TEXT,
        last_error TEXT
      )
    ''');
    final batchColumns = await _getTableColumns(db, 'tracking_batches');
    if (!batchColumns.contains('excluded_count')) {
      await db.execute(
        'ALTER TABLE tracking_batches ADD COLUMN excluded_count '
        'INTEGER NOT NULL DEFAULT 0',
      );
    }
    await db.execute('''
      CREATE TABLE IF NOT EXISTS tracking_batch_items (
        batch_id TEXT NOT NULL,
        actress_id INTEGER NOT NULL,
        actress_name_snapshot TEXT NOT NULL,
        state TEXT NOT NULL DEFAULT 'pending',
        reason TEXT,
        reason_detail TEXT,
        found_count INTEGER NOT NULL DEFAULT 0,
        job_id TEXT,
        duration_ms INTEGER,
        discovered_count INTEGER,
        processed_count INTEGER,
        excluded_work_count INTEGER,
        baseline_codes TEXT NOT NULL DEFAULT '[]',
        updated_at TEXT NOT NULL,
        PRIMARY KEY (batch_id, actress_id),
        FOREIGN KEY (batch_id) REFERENCES tracking_batches(id)
          ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_tracking_batch_items_state '
      'ON tracking_batch_items(batch_id, state)',
    );
    await db.execute('''
      CREATE TABLE IF NOT EXISTS new_work_inbox (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        actress_id INTEGER NOT NULL,
        work_id INTEGER NOT NULL,
        code TEXT NOT NULL COLLATE NOCASE,
        batch_id TEXT,
        discovered_at TEXT NOT NULL,
        seen_at TEXT,
        UNIQUE (actress_id, code),
        FOREIGN KEY (actress_id) REFERENCES actresses(id) ON DELETE CASCADE,
        FOREIGN KEY (work_id) REFERENCES works(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_new_work_inbox_discovered '
      'ON new_work_inbox(discovered_at DESC, id DESC)',
    );
    // Works a scrape decisively excluded for this actress under a given
    // category/policy settings key. Tracking treats them as known so
    // repeat checks stop paging and never re-fetch their details or
    // category evidence; changing category settings changes the key and
    // they are re-evaluated.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS tracking_seen_works (
        actress_id INTEGER NOT NULL,
        code TEXT NOT NULL COLLATE NOCASE,
        outcome TEXT NOT NULL,
        settings_key TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        PRIMARY KEY (actress_id, code, settings_key),
        FOREIGN KEY (actress_id) REFERENCES actresses(id) ON DELETE CASCADE
      )
    ''');
    final itemColumns = await _getTableColumns(db, 'tracking_batch_items');
    for (final column in const [
      'duration_ms',
      'discovered_count',
      'processed_count',
      'excluded_work_count',
    ]) {
      if (!itemColumns.contains(column)) {
        await db.execute(
          'ALTER TABLE tracking_batch_items ADD COLUMN $column INTEGER',
        );
      }
    }
    await db.execute('''
      CREATE TABLE IF NOT EXISTS new_work_ignores (
        actress_id INTEGER NOT NULL,
        code TEXT NOT NULL COLLATE NOCASE,
        created_at TEXT NOT NULL,
        PRIMARY KEY (actress_id, code),
        FOREIGN KEY (actress_id) REFERENCES actresses(id) ON DELETE CASCADE
      )
    ''');
  }

  Future<void> _createSettingsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS settings (
        key TEXT PRIMARY KEY,
        value TEXT
      )
    ''');
  }

  Future<void> _retireStashDbSettings(Database db) async {
    await db.transaction((transaction) async {
      await transaction.delete(
        'settings',
        where: 'key IN (?, ?)',
        whereArgs: ['stashdb_api_key', 'website_session_stashdb'],
      );
      final sources = await transaction.query(
        'settings',
        columns: ['value'],
        where: 'key = ?',
        whereArgs: [scrapeSourceSettingsKey],
      );
      final raw = sources.firstOrNull?['value'] as String?;
      if (raw != null &&
          ScrapeSourceSettings.decode(
            raw,
          ).worksSources.contains(ScrapeSourceId.stashdb)) {
        await transaction.update(
          'settings',
          {
            'value': ScrapeSourceSettings.decodePreferences(
              raw,
            ).encode(asPreferences: true),
          },
          where: 'key = ?',
          whereArgs: [scrapeSourceSettingsKey],
        );
      }
    });
  }

  // 寫入或覆蓋指定設定值。
}
