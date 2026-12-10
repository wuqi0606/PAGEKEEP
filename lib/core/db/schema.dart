/// SQLite 建表语句（v0.1 数据层）。
///
/// 契约来源：`arch/schema.sql` 与 `arch/schema-field-map.json`。
/// 与 arch 方案的差异：v0.1 不建 FTS5 虚拟表与触发器（PMO 定边界：搜索用基础 SQL，
/// FTS5 归 D8 待定项）；[kFts5Statements] 保留为可选路径，数据层启动时尝试创建，
/// 失败即跳过，不影响建表。
library;

/// 数据库版本号，迁移时递增。
///
/// v1：条目、标签、同步游标与写任务（#52 基线）。
/// v2：本地集合（#70）——collections 与 item_collections 关联表。
const int kSchemaVersion = 2;

/// 核心建表语句（顺序即依赖顺序）。
const List<String> kCreateStatements = <String>[
  '''
  CREATE TABLE items (
    id                   TEXT PRIMARY KEY,
    content_key          TEXT NOT NULL,
    source_type          TEXT NOT NULL CHECK (source_type IN ('favorite', 'like', 'bookmark')),
    platform             TEXT NOT NULL CHECK (platform IN ('bilibili', 'zhihu', 'tieba', 'xiaohongshu', 'xiaoheihe', 'browser')),
    native_id            TEXT NOT NULL,
    title                TEXT NOT NULL,
    summary              TEXT,
    url                  TEXT NOT NULL,
    jump_url             TEXT NOT NULL,
    cover_url            TEXT,
    author_name          TEXT,
    author_url           TEXT,
    collected_at         TEXT,
    time_confidence      TEXT NOT NULL CHECK (time_confidence IN ('exact', 'approx', 'unknown')),
    source_folder_id     TEXT,
    source_folder_name   TEXT,
    note                 TEXT,
    status               TEXT NOT NULL CHECK (status IN ('available', 'gone')),
    favorite_state       TEXT NOT NULL CHECK (favorite_state IN ('on', 'off', 'unknown')),
    like_state           TEXT NOT NULL CHECK (like_state IN ('on', 'off', 'unknown')),
    imported_at          TEXT NOT NULL,
    last_seen_at         TEXT NOT NULL,
    import_batch_id      TEXT NOT NULL,
    extra_json           TEXT,
    tags_text            TEXT NOT NULL DEFAULT '',
    local_deleted_at     TEXT,
    UNIQUE (content_key, source_type)
  )
  ''',
  'CREATE INDEX idx_items_platform_collected ON items (platform, collected_at DESC)',
  'CREATE INDEX idx_items_source_folder ON items (source_folder_id)',
  'CREATE INDEX idx_items_import_batch ON items (import_batch_id)',
  'CREATE INDEX idx_items_content_key ON items (content_key)',
  'CREATE INDEX idx_items_state ON items (favorite_state, like_state)',
  'CREATE INDEX idx_items_last_seen ON items (last_seen_at)',
  '''
  CREATE TABLE source_folders (
    id            TEXT PRIMARY KEY,
    platform      TEXT NOT NULL,
    folder_id     TEXT NOT NULL,
    name          TEXT NOT NULL,
    parent_id     TEXT,
    item_count    INTEGER,
    is_private    INTEGER NOT NULL DEFAULT 0,
    sort_order    INTEGER NOT NULL DEFAULT 0,
    UNIQUE (platform, folder_id)
  )
  ''',
  '''
  CREATE TABLE tags (
    id    TEXT PRIMARY KEY,
    name  TEXT NOT NULL COLLATE NOCASE UNIQUE,
    color TEXT
  )
  ''',
  '''
  CREATE TABLE item_tags (
    item_id TEXT NOT NULL REFERENCES items (id) ON DELETE CASCADE,
    tag_id  TEXT NOT NULL REFERENCES tags (id) ON DELETE CASCADE,
    PRIMARY KEY (item_id, tag_id)
  )
  ''',
  'CREATE INDEX idx_item_tags_tag ON item_tags (tag_id)',
  '''
  CREATE TABLE sync_cursors (
    account_id   TEXT NOT NULL,
    scope        TEXT NOT NULL,
    cursor_key   TEXT NOT NULL,
    cursor_value TEXT,
    updated_at   TEXT NOT NULL,
    PRIMARY KEY (account_id, scope, cursor_key)
  )
  ''',
  '''
  CREATE TABLE write_jobs (
    id            TEXT PRIMARY KEY,
    item_id       TEXT NOT NULL REFERENCES items (id) ON DELETE CASCADE,
    content_key   TEXT NOT NULL,
    action        TEXT NOT NULL CHECK (action IN ('favorite_on', 'favorite_off', 'like_on', 'like_off')),
    platform      TEXT NOT NULL,
    status        TEXT NOT NULL CHECK (status IN ('pending', 'succeeded', 'failed', 'unknown')),
    error_code    TEXT,
    attempt       INTEGER NOT NULL DEFAULT 1,
    started_at    TEXT NOT NULL,
    finished_at   TEXT,
    readback_at   TEXT
  )
  ''',
  'CREATE INDEX idx_write_jobs_item ON write_jobs (item_id, started_at DESC)',
  'CREATE INDEX idx_write_jobs_status ON write_jobs (status, started_at)',
];

/// v2 新增：本地集合（#70）。
///
/// - `collections`：集合本身（名称唯一且大小写不敏感；封面条目只做引用，不做
///   外键，条目软删后封面仍保留；sort_order 越小越靠前）。
/// - `item_collections`：条目↔集合多对多，position 是集合内顺序。
///
/// 命名说明：`arch/schema.sql` 把关联表写作 `collection_items`，本实现按 #70
/// 卡面用 `item_collections`（与 `item_tags` 同风格），列与语义与 arch 一致。
const List<String> kCollectionsCreateStatements = <String>[
  '''
  CREATE TABLE collections (
    id            TEXT PRIMARY KEY,
    name          TEXT NOT NULL COLLATE NOCASE UNIQUE,
    description   TEXT,
    cover_item_id TEXT,
    sort_order    INTEGER NOT NULL DEFAULT 0,
    created_at    TEXT NOT NULL,
    updated_at    TEXT NOT NULL
  )
  ''',
  'CREATE INDEX idx_collections_sort ON collections (sort_order)',
  '''
  CREATE TABLE item_collections (
    item_id       TEXT NOT NULL REFERENCES items (id) ON DELETE CASCADE,
    collection_id TEXT NOT NULL REFERENCES collections (id) ON DELETE CASCADE,
    position      INTEGER NOT NULL DEFAULT 0,
    added_at      TEXT NOT NULL,
    PRIMARY KEY (item_id, collection_id)
  )
  ''',
  'CREATE INDEX idx_item_collections_collection ON item_collections (collection_id, position)',
];

/// 可选的 FTS5 语句：可用则建，不可用则整组跳过（v0.1 不依赖）。
const List<String> kFts5Statements = <String>[
  '''
  CREATE VIRTUAL TABLE items_fts USING fts5(
    title, summary, author_name, note, tags_text,
    content = 'items',
    content_rowid = 'rowid',
    tokenize = 'unicode61'
  )
  ''',
  '''
  CREATE TRIGGER items_fts_ai AFTER INSERT ON items BEGIN
    INSERT INTO items_fts (rowid, title, summary, author_name, note, tags_text)
    VALUES (new.rowid, new.title, coalesce(new.summary, ''), coalesce(new.author_name, ''), coalesce(new.note, ''), new.tags_text);
  END
  ''',
  '''
  CREATE TRIGGER items_fts_ad AFTER DELETE ON items BEGIN
    INSERT INTO items_fts (items_fts, rowid, title, summary, author_name, note, tags_text)
    VALUES ('delete', old.rowid, old.title, coalesce(old.summary, ''), coalesce(old.author_name, ''), coalesce(old.note, ''), old.tags_text);
  END
  ''',
  '''
  CREATE TRIGGER items_fts_au AFTER UPDATE ON items BEGIN
    INSERT INTO items_fts (items_fts, rowid, title, summary, author_name, note, tags_text)
    VALUES ('delete', old.rowid, old.title, coalesce(old.summary, ''), coalesce(old.author_name, ''), coalesce(old.note, ''), old.tags_text);
    INSERT INTO items_fts (rowid, title, summary, author_name, note, tags_text)
    VALUES (new.rowid, new.title, coalesce(new.summary, ''), coalesce(new.author_name, ''), coalesce(new.note, ''), new.tags_text);
  END
  ''',
];
