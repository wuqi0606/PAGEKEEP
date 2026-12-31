// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $ItemsTable extends Items with TableInfo<$ItemsTable, ItemRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentKeyMeta = const VerificationMeta(
    'contentKey',
  );
  @override
  late final GeneratedColumn<String> contentKey = GeneratedColumn<String>(
    'contentKey',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceTypeMeta = const VerificationMeta(
    'sourceType',
  );
  @override
  late final GeneratedColumn<String> sourceType = GeneratedColumn<String>(
    'sourceType',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _platformMeta = const VerificationMeta(
    'platform',
  );
  @override
  late final GeneratedColumn<String> platform = GeneratedColumn<String>(
    'platform',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nativeIdMeta = const VerificationMeta(
    'nativeId',
  );
  @override
  late final GeneratedColumn<String> nativeId = GeneratedColumn<String>(
    'nativeId',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _summaryMeta = const VerificationMeta(
    'summary',
  );
  @override
  late final GeneratedColumn<String> summary = GeneratedColumn<String>(
    'summary',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
    'url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _jumpUrlMeta = const VerificationMeta(
    'jumpUrl',
  );
  @override
  late final GeneratedColumn<String> jumpUrl = GeneratedColumn<String>(
    'jumpUrl',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _coverUrlMeta = const VerificationMeta(
    'coverUrl',
  );
  @override
  late final GeneratedColumn<String> coverUrl = GeneratedColumn<String>(
    'coverUrl',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _authorNameMeta = const VerificationMeta(
    'authorName',
  );
  @override
  late final GeneratedColumn<String> authorName = GeneratedColumn<String>(
    'authorName',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _authorUrlMeta = const VerificationMeta(
    'authorUrl',
  );
  @override
  late final GeneratedColumn<String> authorUrl = GeneratedColumn<String>(
    'authorUrl',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _collectedAtMeta = const VerificationMeta(
    'collectedAt',
  );
  @override
  late final GeneratedColumn<String> collectedAt = GeneratedColumn<String>(
    'collectedAt',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _timeConfidenceMeta = const VerificationMeta(
    'timeConfidence',
  );
  @override
  late final GeneratedColumn<String> timeConfidence = GeneratedColumn<String>(
    'timeConfidence',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceFolderIdMeta = const VerificationMeta(
    'sourceFolderId',
  );
  @override
  late final GeneratedColumn<String> sourceFolderId = GeneratedColumn<String>(
    'sourceFolderId',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceFolderNameMeta = const VerificationMeta(
    'sourceFolderName',
  );
  @override
  late final GeneratedColumn<String> sourceFolderName = GeneratedColumn<String>(
    'sourceFolderName',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tagsMeta = const VerificationMeta('tags');
  @override
  late final GeneratedColumn<String> tags = GeneratedColumn<String>(
    'tags',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('available'),
  );
  static const VerificationMeta _favoriteStateMeta = const VerificationMeta(
    'favoriteState',
  );
  @override
  late final GeneratedColumn<String> favoriteState = GeneratedColumn<String>(
    'favoriteState',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('unknown'),
  );
  static const VerificationMeta _likeStateMeta = const VerificationMeta(
    'likeState',
  );
  @override
  late final GeneratedColumn<String> likeState = GeneratedColumn<String>(
    'likeState',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('unknown'),
  );
  static const VerificationMeta _importedAtMeta = const VerificationMeta(
    'importedAt',
  );
  @override
  late final GeneratedColumn<String> importedAt = GeneratedColumn<String>(
    'importedAt',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastSeenAtMeta = const VerificationMeta(
    'lastSeenAt',
  );
  @override
  late final GeneratedColumn<String> lastSeenAt = GeneratedColumn<String>(
    'lastSeenAt',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _importBatchIdMeta = const VerificationMeta(
    'importBatchId',
  );
  @override
  late final GeneratedColumn<String> importBatchId = GeneratedColumn<String>(
    'importBatchId',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _extraMeta = const VerificationMeta('extra');
  @override
  late final GeneratedColumn<String> extra = GeneratedColumn<String>(
    'extra',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    contentKey,
    sourceType,
    platform,
    nativeId,
    title,
    summary,
    url,
    jumpUrl,
    coverUrl,
    authorName,
    authorUrl,
    collectedAt,
    timeConfidence,
    sourceFolderId,
    sourceFolderName,
    tags,
    note,
    status,
    favoriteState,
    likeState,
    importedAt,
    lastSeenAt,
    importBatchId,
    extra,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'items';
  @override
  VerificationContext validateIntegrity(
    Insertable<ItemRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('contentKey')) {
      context.handle(
        _contentKeyMeta,
        contentKey.isAcceptableOrUnknown(data['contentKey']!, _contentKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_contentKeyMeta);
    }
    if (data.containsKey('sourceType')) {
      context.handle(
        _sourceTypeMeta,
        sourceType.isAcceptableOrUnknown(data['sourceType']!, _sourceTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceTypeMeta);
    }
    if (data.containsKey('platform')) {
      context.handle(
        _platformMeta,
        platform.isAcceptableOrUnknown(data['platform']!, _platformMeta),
      );
    } else if (isInserting) {
      context.missing(_platformMeta);
    }
    if (data.containsKey('nativeId')) {
      context.handle(
        _nativeIdMeta,
        nativeId.isAcceptableOrUnknown(data['nativeId']!, _nativeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_nativeIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('summary')) {
      context.handle(
        _summaryMeta,
        summary.isAcceptableOrUnknown(data['summary']!, _summaryMeta),
      );
    }
    if (data.containsKey('url')) {
      context.handle(
        _urlMeta,
        url.isAcceptableOrUnknown(data['url']!, _urlMeta),
      );
    } else if (isInserting) {
      context.missing(_urlMeta);
    }
    if (data.containsKey('jumpUrl')) {
      context.handle(
        _jumpUrlMeta,
        jumpUrl.isAcceptableOrUnknown(data['jumpUrl']!, _jumpUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_jumpUrlMeta);
    }
    if (data.containsKey('coverUrl')) {
      context.handle(
        _coverUrlMeta,
        coverUrl.isAcceptableOrUnknown(data['coverUrl']!, _coverUrlMeta),
      );
    }
    if (data.containsKey('authorName')) {
      context.handle(
        _authorNameMeta,
        authorName.isAcceptableOrUnknown(data['authorName']!, _authorNameMeta),
      );
    }
    if (data.containsKey('authorUrl')) {
      context.handle(
        _authorUrlMeta,
        authorUrl.isAcceptableOrUnknown(data['authorUrl']!, _authorUrlMeta),
      );
    }
    if (data.containsKey('collectedAt')) {
      context.handle(
        _collectedAtMeta,
        collectedAt.isAcceptableOrUnknown(
          data['collectedAt']!,
          _collectedAtMeta,
        ),
      );
    }
    if (data.containsKey('timeConfidence')) {
      context.handle(
        _timeConfidenceMeta,
        timeConfidence.isAcceptableOrUnknown(
          data['timeConfidence']!,
          _timeConfidenceMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_timeConfidenceMeta);
    }
    if (data.containsKey('sourceFolderId')) {
      context.handle(
        _sourceFolderIdMeta,
        sourceFolderId.isAcceptableOrUnknown(
          data['sourceFolderId']!,
          _sourceFolderIdMeta,
        ),
      );
    }
    if (data.containsKey('sourceFolderName')) {
      context.handle(
        _sourceFolderNameMeta,
        sourceFolderName.isAcceptableOrUnknown(
          data['sourceFolderName']!,
          _sourceFolderNameMeta,
        ),
      );
    }
    if (data.containsKey('tags')) {
      context.handle(
        _tagsMeta,
        tags.isAcceptableOrUnknown(data['tags']!, _tagsMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('favoriteState')) {
      context.handle(
        _favoriteStateMeta,
        favoriteState.isAcceptableOrUnknown(
          data['favoriteState']!,
          _favoriteStateMeta,
        ),
      );
    }
    if (data.containsKey('likeState')) {
      context.handle(
        _likeStateMeta,
        likeState.isAcceptableOrUnknown(data['likeState']!, _likeStateMeta),
      );
    }
    if (data.containsKey('importedAt')) {
      context.handle(
        _importedAtMeta,
        importedAt.isAcceptableOrUnknown(data['importedAt']!, _importedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_importedAtMeta);
    }
    if (data.containsKey('lastSeenAt')) {
      context.handle(
        _lastSeenAtMeta,
        lastSeenAt.isAcceptableOrUnknown(data['lastSeenAt']!, _lastSeenAtMeta),
      );
    } else if (isInserting) {
      context.missing(_lastSeenAtMeta);
    }
    if (data.containsKey('importBatchId')) {
      context.handle(
        _importBatchIdMeta,
        importBatchId.isAcceptableOrUnknown(
          data['importBatchId']!,
          _importBatchIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_importBatchIdMeta);
    }
    if (data.containsKey('extra')) {
      context.handle(
        _extraMeta,
        extra.isAcceptableOrUnknown(data['extra']!, _extraMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ItemRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ItemRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      contentKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}contentKey'],
      )!,
      sourceType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sourceType'],
      )!,
      platform: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}platform'],
      )!,
      nativeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nativeId'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      summary: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}summary'],
      ),
      url: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url'],
      )!,
      jumpUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}jumpUrl'],
      )!,
      coverUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}coverUrl'],
      ),
      authorName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}authorName'],
      ),
      authorUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}authorUrl'],
      ),
      collectedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}collectedAt'],
      ),
      timeConfidence: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}timeConfidence'],
      )!,
      sourceFolderId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sourceFolderId'],
      ),
      sourceFolderName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sourceFolderName'],
      ),
      tags: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tags'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      favoriteState: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}favoriteState'],
      )!,
      likeState: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}likeState'],
      )!,
      importedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}importedAt'],
      )!,
      lastSeenAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lastSeenAt'],
      )!,
      importBatchId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}importBatchId'],
      )!,
      extra: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}extra'],
      ),
    );
  }

  @override
  $ItemsTable createAlias(String alias) {
    return $ItemsTable(attachedDatabase, alias);
  }
}

class ItemRow extends DataClass implements Insertable<ItemRow> {
  final String id;
  final String contentKey;
  final String sourceType;
  final String platform;
  final String nativeId;
  final String title;
  final String? summary;
  final String url;
  final String jumpUrl;
  final String? coverUrl;
  final String? authorName;
  final String? authorUrl;
  final String? collectedAt;
  final String timeConfidence;
  final String? sourceFolderId;
  final String? sourceFolderName;
  final String tags;
  final String? note;
  final String status;
  final String favoriteState;
  final String likeState;
  final String importedAt;
  final String lastSeenAt;
  final String importBatchId;
  final String? extra;
  const ItemRow({
    required this.id,
    required this.contentKey,
    required this.sourceType,
    required this.platform,
    required this.nativeId,
    required this.title,
    this.summary,
    required this.url,
    required this.jumpUrl,
    this.coverUrl,
    this.authorName,
    this.authorUrl,
    this.collectedAt,
    required this.timeConfidence,
    this.sourceFolderId,
    this.sourceFolderName,
    required this.tags,
    this.note,
    required this.status,
    required this.favoriteState,
    required this.likeState,
    required this.importedAt,
    required this.lastSeenAt,
    required this.importBatchId,
    this.extra,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['contentKey'] = Variable<String>(contentKey);
    map['sourceType'] = Variable<String>(sourceType);
    map['platform'] = Variable<String>(platform);
    map['nativeId'] = Variable<String>(nativeId);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || summary != null) {
      map['summary'] = Variable<String>(summary);
    }
    map['url'] = Variable<String>(url);
    map['jumpUrl'] = Variable<String>(jumpUrl);
    if (!nullToAbsent || coverUrl != null) {
      map['coverUrl'] = Variable<String>(coverUrl);
    }
    if (!nullToAbsent || authorName != null) {
      map['authorName'] = Variable<String>(authorName);
    }
    if (!nullToAbsent || authorUrl != null) {
      map['authorUrl'] = Variable<String>(authorUrl);
    }
    if (!nullToAbsent || collectedAt != null) {
      map['collectedAt'] = Variable<String>(collectedAt);
    }
    map['timeConfidence'] = Variable<String>(timeConfidence);
    if (!nullToAbsent || sourceFolderId != null) {
      map['sourceFolderId'] = Variable<String>(sourceFolderId);
    }
    if (!nullToAbsent || sourceFolderName != null) {
      map['sourceFolderName'] = Variable<String>(sourceFolderName);
    }
    map['tags'] = Variable<String>(tags);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    map['status'] = Variable<String>(status);
    map['favoriteState'] = Variable<String>(favoriteState);
    map['likeState'] = Variable<String>(likeState);
    map['importedAt'] = Variable<String>(importedAt);
    map['lastSeenAt'] = Variable<String>(lastSeenAt);
    map['importBatchId'] = Variable<String>(importBatchId);
    if (!nullToAbsent || extra != null) {
      map['extra'] = Variable<String>(extra);
    }
    return map;
  }

  ItemsCompanion toCompanion(bool nullToAbsent) {
    return ItemsCompanion(
      id: Value(id),
      contentKey: Value(contentKey),
      sourceType: Value(sourceType),
      platform: Value(platform),
      nativeId: Value(nativeId),
      title: Value(title),
      summary: summary == null && nullToAbsent
          ? const Value.absent()
          : Value(summary),
      url: Value(url),
      jumpUrl: Value(jumpUrl),
      coverUrl: coverUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(coverUrl),
      authorName: authorName == null && nullToAbsent
          ? const Value.absent()
          : Value(authorName),
      authorUrl: authorUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(authorUrl),
      collectedAt: collectedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(collectedAt),
      timeConfidence: Value(timeConfidence),
      sourceFolderId: sourceFolderId == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceFolderId),
      sourceFolderName: sourceFolderName == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceFolderName),
      tags: Value(tags),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      status: Value(status),
      favoriteState: Value(favoriteState),
      likeState: Value(likeState),
      importedAt: Value(importedAt),
      lastSeenAt: Value(lastSeenAt),
      importBatchId: Value(importBatchId),
      extra: extra == null && nullToAbsent
          ? const Value.absent()
          : Value(extra),
    );
  }

  factory ItemRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ItemRow(
      id: serializer.fromJson<String>(json['id']),
      contentKey: serializer.fromJson<String>(json['contentKey']),
      sourceType: serializer.fromJson<String>(json['sourceType']),
      platform: serializer.fromJson<String>(json['platform']),
      nativeId: serializer.fromJson<String>(json['nativeId']),
      title: serializer.fromJson<String>(json['title']),
      summary: serializer.fromJson<String?>(json['summary']),
      url: serializer.fromJson<String>(json['url']),
      jumpUrl: serializer.fromJson<String>(json['jumpUrl']),
      coverUrl: serializer.fromJson<String?>(json['coverUrl']),
      authorName: serializer.fromJson<String?>(json['authorName']),
      authorUrl: serializer.fromJson<String?>(json['authorUrl']),
      collectedAt: serializer.fromJson<String?>(json['collectedAt']),
      timeConfidence: serializer.fromJson<String>(json['timeConfidence']),
      sourceFolderId: serializer.fromJson<String?>(json['sourceFolderId']),
      sourceFolderName: serializer.fromJson<String?>(json['sourceFolderName']),
      tags: serializer.fromJson<String>(json['tags']),
      note: serializer.fromJson<String?>(json['note']),
      status: serializer.fromJson<String>(json['status']),
      favoriteState: serializer.fromJson<String>(json['favoriteState']),
      likeState: serializer.fromJson<String>(json['likeState']),
      importedAt: serializer.fromJson<String>(json['importedAt']),
      lastSeenAt: serializer.fromJson<String>(json['lastSeenAt']),
      importBatchId: serializer.fromJson<String>(json['importBatchId']),
      extra: serializer.fromJson<String?>(json['extra']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'contentKey': serializer.toJson<String>(contentKey),
      'sourceType': serializer.toJson<String>(sourceType),
      'platform': serializer.toJson<String>(platform),
      'nativeId': serializer.toJson<String>(nativeId),
      'title': serializer.toJson<String>(title),
      'summary': serializer.toJson<String?>(summary),
      'url': serializer.toJson<String>(url),
      'jumpUrl': serializer.toJson<String>(jumpUrl),
      'coverUrl': serializer.toJson<String?>(coverUrl),
      'authorName': serializer.toJson<String?>(authorName),
      'authorUrl': serializer.toJson<String?>(authorUrl),
      'collectedAt': serializer.toJson<String?>(collectedAt),
      'timeConfidence': serializer.toJson<String>(timeConfidence),
      'sourceFolderId': serializer.toJson<String?>(sourceFolderId),
      'sourceFolderName': serializer.toJson<String?>(sourceFolderName),
      'tags': serializer.toJson<String>(tags),
      'note': serializer.toJson<String?>(note),
      'status': serializer.toJson<String>(status),
      'favoriteState': serializer.toJson<String>(favoriteState),
      'likeState': serializer.toJson<String>(likeState),
      'importedAt': serializer.toJson<String>(importedAt),
      'lastSeenAt': serializer.toJson<String>(lastSeenAt),
      'importBatchId': serializer.toJson<String>(importBatchId),
      'extra': serializer.toJson<String?>(extra),
    };
  }

  ItemRow copyWith({
    String? id,
    String? contentKey,
    String? sourceType,
    String? platform,
    String? nativeId,
    String? title,
    Value<String?> summary = const Value.absent(),
    String? url,
    String? jumpUrl,
    Value<String?> coverUrl = const Value.absent(),
    Value<String?> authorName = const Value.absent(),
    Value<String?> authorUrl = const Value.absent(),
    Value<String?> collectedAt = const Value.absent(),
    String? timeConfidence,
    Value<String?> sourceFolderId = const Value.absent(),
    Value<String?> sourceFolderName = const Value.absent(),
    String? tags,
    Value<String?> note = const Value.absent(),
    String? status,
    String? favoriteState,
    String? likeState,
    String? importedAt,
    String? lastSeenAt,
    String? importBatchId,
    Value<String?> extra = const Value.absent(),
  }) => ItemRow(
    id: id ?? this.id,
    contentKey: contentKey ?? this.contentKey,
    sourceType: sourceType ?? this.sourceType,
    platform: platform ?? this.platform,
    nativeId: nativeId ?? this.nativeId,
    title: title ?? this.title,
    summary: summary.present ? summary.value : this.summary,
    url: url ?? this.url,
    jumpUrl: jumpUrl ?? this.jumpUrl,
    coverUrl: coverUrl.present ? coverUrl.value : this.coverUrl,
    authorName: authorName.present ? authorName.value : this.authorName,
    authorUrl: authorUrl.present ? authorUrl.value : this.authorUrl,
    collectedAt: collectedAt.present ? collectedAt.value : this.collectedAt,
    timeConfidence: timeConfidence ?? this.timeConfidence,
    sourceFolderId: sourceFolderId.present
        ? sourceFolderId.value
        : this.sourceFolderId,
    sourceFolderName: sourceFolderName.present
        ? sourceFolderName.value
        : this.sourceFolderName,
    tags: tags ?? this.tags,
    note: note.present ? note.value : this.note,
    status: status ?? this.status,
    favoriteState: favoriteState ?? this.favoriteState,
    likeState: likeState ?? this.likeState,
    importedAt: importedAt ?? this.importedAt,
    lastSeenAt: lastSeenAt ?? this.lastSeenAt,
    importBatchId: importBatchId ?? this.importBatchId,
    extra: extra.present ? extra.value : this.extra,
  );
  ItemRow copyWithCompanion(ItemsCompanion data) {
    return ItemRow(
      id: data.id.present ? data.id.value : this.id,
      contentKey: data.contentKey.present
          ? data.contentKey.value
          : this.contentKey,
      sourceType: data.sourceType.present
          ? data.sourceType.value
          : this.sourceType,
      platform: data.platform.present ? data.platform.value : this.platform,
      nativeId: data.nativeId.present ? data.nativeId.value : this.nativeId,
      title: data.title.present ? data.title.value : this.title,
      summary: data.summary.present ? data.summary.value : this.summary,
      url: data.url.present ? data.url.value : this.url,
      jumpUrl: data.jumpUrl.present ? data.jumpUrl.value : this.jumpUrl,
      coverUrl: data.coverUrl.present ? data.coverUrl.value : this.coverUrl,
      authorName: data.authorName.present
          ? data.authorName.value
          : this.authorName,
      authorUrl: data.authorUrl.present ? data.authorUrl.value : this.authorUrl,
      collectedAt: data.collectedAt.present
          ? data.collectedAt.value
          : this.collectedAt,
      timeConfidence: data.timeConfidence.present
          ? data.timeConfidence.value
          : this.timeConfidence,
      sourceFolderId: data.sourceFolderId.present
          ? data.sourceFolderId.value
          : this.sourceFolderId,
      sourceFolderName: data.sourceFolderName.present
          ? data.sourceFolderName.value
          : this.sourceFolderName,
      tags: data.tags.present ? data.tags.value : this.tags,
      note: data.note.present ? data.note.value : this.note,
      status: data.status.present ? data.status.value : this.status,
      favoriteState: data.favoriteState.present
          ? data.favoriteState.value
          : this.favoriteState,
      likeState: data.likeState.present ? data.likeState.value : this.likeState,
      importedAt: data.importedAt.present
          ? data.importedAt.value
          : this.importedAt,
      lastSeenAt: data.lastSeenAt.present
          ? data.lastSeenAt.value
          : this.lastSeenAt,
      importBatchId: data.importBatchId.present
          ? data.importBatchId.value
          : this.importBatchId,
      extra: data.extra.present ? data.extra.value : this.extra,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ItemRow(')
          ..write('id: $id, ')
          ..write('contentKey: $contentKey, ')
          ..write('sourceType: $sourceType, ')
          ..write('platform: $platform, ')
          ..write('nativeId: $nativeId, ')
          ..write('title: $title, ')
          ..write('summary: $summary, ')
          ..write('url: $url, ')
          ..write('jumpUrl: $jumpUrl, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('authorName: $authorName, ')
          ..write('authorUrl: $authorUrl, ')
          ..write('collectedAt: $collectedAt, ')
          ..write('timeConfidence: $timeConfidence, ')
          ..write('sourceFolderId: $sourceFolderId, ')
          ..write('sourceFolderName: $sourceFolderName, ')
          ..write('tags: $tags, ')
          ..write('note: $note, ')
          ..write('status: $status, ')
          ..write('favoriteState: $favoriteState, ')
          ..write('likeState: $likeState, ')
          ..write('importedAt: $importedAt, ')
          ..write('lastSeenAt: $lastSeenAt, ')
          ..write('importBatchId: $importBatchId, ')
          ..write('extra: $extra')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    contentKey,
    sourceType,
    platform,
    nativeId,
    title,
    summary,
    url,
    jumpUrl,
    coverUrl,
    authorName,
    authorUrl,
    collectedAt,
    timeConfidence,
    sourceFolderId,
    sourceFolderName,
    tags,
    note,
    status,
    favoriteState,
    likeState,
    importedAt,
    lastSeenAt,
    importBatchId,
    extra,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ItemRow &&
          other.id == this.id &&
          other.contentKey == this.contentKey &&
          other.sourceType == this.sourceType &&
          other.platform == this.platform &&
          other.nativeId == this.nativeId &&
          other.title == this.title &&
          other.summary == this.summary &&
          other.url == this.url &&
          other.jumpUrl == this.jumpUrl &&
          other.coverUrl == this.coverUrl &&
          other.authorName == this.authorName &&
          other.authorUrl == this.authorUrl &&
          other.collectedAt == this.collectedAt &&
          other.timeConfidence == this.timeConfidence &&
          other.sourceFolderId == this.sourceFolderId &&
          other.sourceFolderName == this.sourceFolderName &&
          other.tags == this.tags &&
          other.note == this.note &&
          other.status == this.status &&
          other.favoriteState == this.favoriteState &&
          other.likeState == this.likeState &&
          other.importedAt == this.importedAt &&
          other.lastSeenAt == this.lastSeenAt &&
          other.importBatchId == this.importBatchId &&
          other.extra == this.extra);
}

class ItemsCompanion extends UpdateCompanion<ItemRow> {
  final Value<String> id;
  final Value<String> contentKey;
  final Value<String> sourceType;
  final Value<String> platform;
  final Value<String> nativeId;
  final Value<String> title;
  final Value<String?> summary;
  final Value<String> url;
  final Value<String> jumpUrl;
  final Value<String?> coverUrl;
  final Value<String?> authorName;
  final Value<String?> authorUrl;
  final Value<String?> collectedAt;
  final Value<String> timeConfidence;
  final Value<String?> sourceFolderId;
  final Value<String?> sourceFolderName;
  final Value<String> tags;
  final Value<String?> note;
  final Value<String> status;
  final Value<String> favoriteState;
  final Value<String> likeState;
  final Value<String> importedAt;
  final Value<String> lastSeenAt;
  final Value<String> importBatchId;
  final Value<String?> extra;
  final Value<int> rowid;
  const ItemsCompanion({
    this.id = const Value.absent(),
    this.contentKey = const Value.absent(),
    this.sourceType = const Value.absent(),
    this.platform = const Value.absent(),
    this.nativeId = const Value.absent(),
    this.title = const Value.absent(),
    this.summary = const Value.absent(),
    this.url = const Value.absent(),
    this.jumpUrl = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.authorName = const Value.absent(),
    this.authorUrl = const Value.absent(),
    this.collectedAt = const Value.absent(),
    this.timeConfidence = const Value.absent(),
    this.sourceFolderId = const Value.absent(),
    this.sourceFolderName = const Value.absent(),
    this.tags = const Value.absent(),
    this.note = const Value.absent(),
    this.status = const Value.absent(),
    this.favoriteState = const Value.absent(),
    this.likeState = const Value.absent(),
    this.importedAt = const Value.absent(),
    this.lastSeenAt = const Value.absent(),
    this.importBatchId = const Value.absent(),
    this.extra = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ItemsCompanion.insert({
    required String id,
    required String contentKey,
    required String sourceType,
    required String platform,
    required String nativeId,
    required String title,
    this.summary = const Value.absent(),
    required String url,
    required String jumpUrl,
    this.coverUrl = const Value.absent(),
    this.authorName = const Value.absent(),
    this.authorUrl = const Value.absent(),
    this.collectedAt = const Value.absent(),
    required String timeConfidence,
    this.sourceFolderId = const Value.absent(),
    this.sourceFolderName = const Value.absent(),
    this.tags = const Value.absent(),
    this.note = const Value.absent(),
    this.status = const Value.absent(),
    this.favoriteState = const Value.absent(),
    this.likeState = const Value.absent(),
    required String importedAt,
    required String lastSeenAt,
    required String importBatchId,
    this.extra = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       contentKey = Value(contentKey),
       sourceType = Value(sourceType),
       platform = Value(platform),
       nativeId = Value(nativeId),
       title = Value(title),
       url = Value(url),
       jumpUrl = Value(jumpUrl),
       timeConfidence = Value(timeConfidence),
       importedAt = Value(importedAt),
       lastSeenAt = Value(lastSeenAt),
       importBatchId = Value(importBatchId);
  static Insertable<ItemRow> custom({
    Expression<String>? id,
    Expression<String>? contentKey,
    Expression<String>? sourceType,
    Expression<String>? platform,
    Expression<String>? nativeId,
    Expression<String>? title,
    Expression<String>? summary,
    Expression<String>? url,
    Expression<String>? jumpUrl,
    Expression<String>? coverUrl,
    Expression<String>? authorName,
    Expression<String>? authorUrl,
    Expression<String>? collectedAt,
    Expression<String>? timeConfidence,
    Expression<String>? sourceFolderId,
    Expression<String>? sourceFolderName,
    Expression<String>? tags,
    Expression<String>? note,
    Expression<String>? status,
    Expression<String>? favoriteState,
    Expression<String>? likeState,
    Expression<String>? importedAt,
    Expression<String>? lastSeenAt,
    Expression<String>? importBatchId,
    Expression<String>? extra,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (contentKey != null) 'contentKey': contentKey,
      if (sourceType != null) 'sourceType': sourceType,
      if (platform != null) 'platform': platform,
      if (nativeId != null) 'nativeId': nativeId,
      if (title != null) 'title': title,
      if (summary != null) 'summary': summary,
      if (url != null) 'url': url,
      if (jumpUrl != null) 'jumpUrl': jumpUrl,
      if (coverUrl != null) 'coverUrl': coverUrl,
      if (authorName != null) 'authorName': authorName,
      if (authorUrl != null) 'authorUrl': authorUrl,
      if (collectedAt != null) 'collectedAt': collectedAt,
      if (timeConfidence != null) 'timeConfidence': timeConfidence,
      if (sourceFolderId != null) 'sourceFolderId': sourceFolderId,
      if (sourceFolderName != null) 'sourceFolderName': sourceFolderName,
      if (tags != null) 'tags': tags,
      if (note != null) 'note': note,
      if (status != null) 'status': status,
      if (favoriteState != null) 'favoriteState': favoriteState,
      if (likeState != null) 'likeState': likeState,
      if (importedAt != null) 'importedAt': importedAt,
      if (lastSeenAt != null) 'lastSeenAt': lastSeenAt,
      if (importBatchId != null) 'importBatchId': importBatchId,
      if (extra != null) 'extra': extra,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ItemsCompanion copyWith({
    Value<String>? id,
    Value<String>? contentKey,
    Value<String>? sourceType,
    Value<String>? platform,
    Value<String>? nativeId,
    Value<String>? title,
    Value<String?>? summary,
    Value<String>? url,
    Value<String>? jumpUrl,
    Value<String?>? coverUrl,
    Value<String?>? authorName,
    Value<String?>? authorUrl,
    Value<String?>? collectedAt,
    Value<String>? timeConfidence,
    Value<String?>? sourceFolderId,
    Value<String?>? sourceFolderName,
    Value<String>? tags,
    Value<String?>? note,
    Value<String>? status,
    Value<String>? favoriteState,
    Value<String>? likeState,
    Value<String>? importedAt,
    Value<String>? lastSeenAt,
    Value<String>? importBatchId,
    Value<String?>? extra,
    Value<int>? rowid,
  }) {
    return ItemsCompanion(
      id: id ?? this.id,
      contentKey: contentKey ?? this.contentKey,
      sourceType: sourceType ?? this.sourceType,
      platform: platform ?? this.platform,
      nativeId: nativeId ?? this.nativeId,
      title: title ?? this.title,
      summary: summary ?? this.summary,
      url: url ?? this.url,
      jumpUrl: jumpUrl ?? this.jumpUrl,
      coverUrl: coverUrl ?? this.coverUrl,
      authorName: authorName ?? this.authorName,
      authorUrl: authorUrl ?? this.authorUrl,
      collectedAt: collectedAt ?? this.collectedAt,
      timeConfidence: timeConfidence ?? this.timeConfidence,
      sourceFolderId: sourceFolderId ?? this.sourceFolderId,
      sourceFolderName: sourceFolderName ?? this.sourceFolderName,
      tags: tags ?? this.tags,
      note: note ?? this.note,
      status: status ?? this.status,
      favoriteState: favoriteState ?? this.favoriteState,
      likeState: likeState ?? this.likeState,
      importedAt: importedAt ?? this.importedAt,
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
      importBatchId: importBatchId ?? this.importBatchId,
      extra: extra ?? this.extra,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (contentKey.present) {
      map['contentKey'] = Variable<String>(contentKey.value);
    }
    if (sourceType.present) {
      map['sourceType'] = Variable<String>(sourceType.value);
    }
    if (platform.present) {
      map['platform'] = Variable<String>(platform.value);
    }
    if (nativeId.present) {
      map['nativeId'] = Variable<String>(nativeId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (summary.present) {
      map['summary'] = Variable<String>(summary.value);
    }
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (jumpUrl.present) {
      map['jumpUrl'] = Variable<String>(jumpUrl.value);
    }
    if (coverUrl.present) {
      map['coverUrl'] = Variable<String>(coverUrl.value);
    }
    if (authorName.present) {
      map['authorName'] = Variable<String>(authorName.value);
    }
    if (authorUrl.present) {
      map['authorUrl'] = Variable<String>(authorUrl.value);
    }
    if (collectedAt.present) {
      map['collectedAt'] = Variable<String>(collectedAt.value);
    }
    if (timeConfidence.present) {
      map['timeConfidence'] = Variable<String>(timeConfidence.value);
    }
    if (sourceFolderId.present) {
      map['sourceFolderId'] = Variable<String>(sourceFolderId.value);
    }
    if (sourceFolderName.present) {
      map['sourceFolderName'] = Variable<String>(sourceFolderName.value);
    }
    if (tags.present) {
      map['tags'] = Variable<String>(tags.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (favoriteState.present) {
      map['favoriteState'] = Variable<String>(favoriteState.value);
    }
    if (likeState.present) {
      map['likeState'] = Variable<String>(likeState.value);
    }
    if (importedAt.present) {
      map['importedAt'] = Variable<String>(importedAt.value);
    }
    if (lastSeenAt.present) {
      map['lastSeenAt'] = Variable<String>(lastSeenAt.value);
    }
    if (importBatchId.present) {
      map['importBatchId'] = Variable<String>(importBatchId.value);
    }
    if (extra.present) {
      map['extra'] = Variable<String>(extra.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ItemsCompanion(')
          ..write('id: $id, ')
          ..write('contentKey: $contentKey, ')
          ..write('sourceType: $sourceType, ')
          ..write('platform: $platform, ')
          ..write('nativeId: $nativeId, ')
          ..write('title: $title, ')
          ..write('summary: $summary, ')
          ..write('url: $url, ')
          ..write('jumpUrl: $jumpUrl, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('authorName: $authorName, ')
          ..write('authorUrl: $authorUrl, ')
          ..write('collectedAt: $collectedAt, ')
          ..write('timeConfidence: $timeConfidence, ')
          ..write('sourceFolderId: $sourceFolderId, ')
          ..write('sourceFolderName: $sourceFolderName, ')
          ..write('tags: $tags, ')
          ..write('note: $note, ')
          ..write('status: $status, ')
          ..write('favoriteState: $favoriteState, ')
          ..write('likeState: $likeState, ')
          ..write('importedAt: $importedAt, ')
          ..write('lastSeenAt: $lastSeenAt, ')
          ..write('importBatchId: $importBatchId, ')
          ..write('extra: $extra, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncUnitsTable extends SyncUnits
    with TableInfo<$SyncUnitsTable, SyncUnitRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncUnitsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _platformMeta = const VerificationMeta(
    'platform',
  );
  @override
  late final GeneratedColumn<String> platform = GeneratedColumn<String>(
    'platform',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _folderIdMeta = const VerificationMeta(
    'folderId',
  );
  @override
  late final GeneratedColumn<String> folderId = GeneratedColumn<String>(
    'folder_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _folderNameMeta = const VerificationMeta(
    'folderName',
  );
  @override
  late final GeneratedColumn<String> folderName = GeneratedColumn<String>(
    'folder_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemCountMeta = const VerificationMeta(
    'itemCount',
  );
  @override
  late final GeneratedColumn<int> itemCount = GeneratedColumn<int>(
    'item_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('normal'),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    platform,
    folderId,
    folderName,
    name,
    itemCount,
    status,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_units';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncUnitRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('platform')) {
      context.handle(
        _platformMeta,
        platform.isAcceptableOrUnknown(data['platform']!, _platformMeta),
      );
    } else if (isInserting) {
      context.missing(_platformMeta);
    }
    if (data.containsKey('folder_id')) {
      context.handle(
        _folderIdMeta,
        folderId.isAcceptableOrUnknown(data['folder_id']!, _folderIdMeta),
      );
    } else if (isInserting) {
      context.missing(_folderIdMeta);
    }
    if (data.containsKey('folder_name')) {
      context.handle(
        _folderNameMeta,
        folderName.isAcceptableOrUnknown(data['folder_name']!, _folderNameMeta),
      );
    } else if (isInserting) {
      context.missing(_folderNameMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('item_count')) {
      context.handle(
        _itemCountMeta,
        itemCount.isAcceptableOrUnknown(data['item_count']!, _itemCountMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {platform, folderId},
  ];
  @override
  SyncUnitRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncUnitRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      platform: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}platform'],
      )!,
      folderId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}folder_id'],
      )!,
      folderName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}folder_name'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      itemCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}item_count'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $SyncUnitsTable createAlias(String alias) {
    return $SyncUnitsTable(attachedDatabase, alias);
  }
}

class SyncUnitRow extends DataClass implements Insertable<SyncUnitRow> {
  final String id;
  final String platform;
  final String folderId;
  final String folderName;
  final String name;
  final int itemCount;
  final String status;
  final String createdAt;
  const SyncUnitRow({
    required this.id,
    required this.platform,
    required this.folderId,
    required this.folderName,
    required this.name,
    required this.itemCount,
    required this.status,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['platform'] = Variable<String>(platform);
    map['folder_id'] = Variable<String>(folderId);
    map['folder_name'] = Variable<String>(folderName);
    map['name'] = Variable<String>(name);
    map['item_count'] = Variable<int>(itemCount);
    map['status'] = Variable<String>(status);
    map['created_at'] = Variable<String>(createdAt);
    return map;
  }

  SyncUnitsCompanion toCompanion(bool nullToAbsent) {
    return SyncUnitsCompanion(
      id: Value(id),
      platform: Value(platform),
      folderId: Value(folderId),
      folderName: Value(folderName),
      name: Value(name),
      itemCount: Value(itemCount),
      status: Value(status),
      createdAt: Value(createdAt),
    );
  }

  factory SyncUnitRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncUnitRow(
      id: serializer.fromJson<String>(json['id']),
      platform: serializer.fromJson<String>(json['platform']),
      folderId: serializer.fromJson<String>(json['folderId']),
      folderName: serializer.fromJson<String>(json['folderName']),
      name: serializer.fromJson<String>(json['name']),
      itemCount: serializer.fromJson<int>(json['itemCount']),
      status: serializer.fromJson<String>(json['status']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'platform': serializer.toJson<String>(platform),
      'folderId': serializer.toJson<String>(folderId),
      'folderName': serializer.toJson<String>(folderName),
      'name': serializer.toJson<String>(name),
      'itemCount': serializer.toJson<int>(itemCount),
      'status': serializer.toJson<String>(status),
      'createdAt': serializer.toJson<String>(createdAt),
    };
  }

  SyncUnitRow copyWith({
    String? id,
    String? platform,
    String? folderId,
    String? folderName,
    String? name,
    int? itemCount,
    String? status,
    String? createdAt,
  }) => SyncUnitRow(
    id: id ?? this.id,
    platform: platform ?? this.platform,
    folderId: folderId ?? this.folderId,
    folderName: folderName ?? this.folderName,
    name: name ?? this.name,
    itemCount: itemCount ?? this.itemCount,
    status: status ?? this.status,
    createdAt: createdAt ?? this.createdAt,
  );
  SyncUnitRow copyWithCompanion(SyncUnitsCompanion data) {
    return SyncUnitRow(
      id: data.id.present ? data.id.value : this.id,
      platform: data.platform.present ? data.platform.value : this.platform,
      folderId: data.folderId.present ? data.folderId.value : this.folderId,
      folderName: data.folderName.present
          ? data.folderName.value
          : this.folderName,
      name: data.name.present ? data.name.value : this.name,
      itemCount: data.itemCount.present ? data.itemCount.value : this.itemCount,
      status: data.status.present ? data.status.value : this.status,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncUnitRow(')
          ..write('id: $id, ')
          ..write('platform: $platform, ')
          ..write('folderId: $folderId, ')
          ..write('folderName: $folderName, ')
          ..write('name: $name, ')
          ..write('itemCount: $itemCount, ')
          ..write('status: $status, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    platform,
    folderId,
    folderName,
    name,
    itemCount,
    status,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncUnitRow &&
          other.id == this.id &&
          other.platform == this.platform &&
          other.folderId == this.folderId &&
          other.folderName == this.folderName &&
          other.name == this.name &&
          other.itemCount == this.itemCount &&
          other.status == this.status &&
          other.createdAt == this.createdAt);
}

class SyncUnitsCompanion extends UpdateCompanion<SyncUnitRow> {
  final Value<String> id;
  final Value<String> platform;
  final Value<String> folderId;
  final Value<String> folderName;
  final Value<String> name;
  final Value<int> itemCount;
  final Value<String> status;
  final Value<String> createdAt;
  final Value<int> rowid;
  const SyncUnitsCompanion({
    this.id = const Value.absent(),
    this.platform = const Value.absent(),
    this.folderId = const Value.absent(),
    this.folderName = const Value.absent(),
    this.name = const Value.absent(),
    this.itemCount = const Value.absent(),
    this.status = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncUnitsCompanion.insert({
    required String id,
    required String platform,
    required String folderId,
    required String folderName,
    required String name,
    this.itemCount = const Value.absent(),
    this.status = const Value.absent(),
    required String createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       platform = Value(platform),
       folderId = Value(folderId),
       folderName = Value(folderName),
       name = Value(name),
       createdAt = Value(createdAt);
  static Insertable<SyncUnitRow> custom({
    Expression<String>? id,
    Expression<String>? platform,
    Expression<String>? folderId,
    Expression<String>? folderName,
    Expression<String>? name,
    Expression<int>? itemCount,
    Expression<String>? status,
    Expression<String>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (platform != null) 'platform': platform,
      if (folderId != null) 'folder_id': folderId,
      if (folderName != null) 'folder_name': folderName,
      if (name != null) 'name': name,
      if (itemCount != null) 'item_count': itemCount,
      if (status != null) 'status': status,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncUnitsCompanion copyWith({
    Value<String>? id,
    Value<String>? platform,
    Value<String>? folderId,
    Value<String>? folderName,
    Value<String>? name,
    Value<int>? itemCount,
    Value<String>? status,
    Value<String>? createdAt,
    Value<int>? rowid,
  }) {
    return SyncUnitsCompanion(
      id: id ?? this.id,
      platform: platform ?? this.platform,
      folderId: folderId ?? this.folderId,
      folderName: folderName ?? this.folderName,
      name: name ?? this.name,
      itemCount: itemCount ?? this.itemCount,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (platform.present) {
      map['platform'] = Variable<String>(platform.value);
    }
    if (folderId.present) {
      map['folder_id'] = Variable<String>(folderId.value);
    }
    if (folderName.present) {
      map['folder_name'] = Variable<String>(folderName.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (itemCount.present) {
      map['item_count'] = Variable<int>(itemCount.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncUnitsCompanion(')
          ..write('id: $id, ')
          ..write('platform: $platform, ')
          ..write('folderId: $folderId, ')
          ..write('folderName: $folderName, ')
          ..write('name: $name, ')
          ..write('itemCount: $itemCount, ')
          ..write('status: $status, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TrashItemsTable extends TrashItems
    with TableInfo<$TrashItemsTable, TrashItemRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TrashItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _platformMeta = const VerificationMeta(
    'platform',
  );
  @override
  late final GeneratedColumn<String> platform = GeneratedColumn<String>(
    'platform',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tagsMeta = const VerificationMeta('tags');
  @override
  late final GeneratedColumn<String> tags = GeneratedColumn<String>(
    'tags',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _collectionNameMeta = const VerificationMeta(
    'collectionName',
  );
  @override
  late final GeneratedColumn<String> collectionName = GeneratedColumn<String>(
    'collection_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _collectionAvailableMeta =
      const VerificationMeta('collectionAvailable');
  @override
  late final GeneratedColumn<int> collectionAvailable = GeneratedColumn<int>(
    'collection_available',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<String> deletedAt = GeneratedColumn<String>(
    'deleted_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _expiresAtMeta = const VerificationMeta(
    'expiresAt',
  );
  @override
  late final GeneratedColumn<String> expiresAt = GeneratedColumn<String>(
    'expires_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    title,
    platform,
    tags,
    note,
    collectionName,
    collectionAvailable,
    deletedAt,
    expiresAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'trash_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<TrashItemRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('platform')) {
      context.handle(
        _platformMeta,
        platform.isAcceptableOrUnknown(data['platform']!, _platformMeta),
      );
    } else if (isInserting) {
      context.missing(_platformMeta);
    }
    if (data.containsKey('tags')) {
      context.handle(
        _tagsMeta,
        tags.isAcceptableOrUnknown(data['tags']!, _tagsMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('collection_name')) {
      context.handle(
        _collectionNameMeta,
        collectionName.isAcceptableOrUnknown(
          data['collection_name']!,
          _collectionNameMeta,
        ),
      );
    }
    if (data.containsKey('collection_available')) {
      context.handle(
        _collectionAvailableMeta,
        collectionAvailable.isAcceptableOrUnknown(
          data['collection_available']!,
          _collectionAvailableMeta,
        ),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_deletedAtMeta);
    }
    if (data.containsKey('expires_at')) {
      context.handle(
        _expiresAtMeta,
        expiresAt.isAcceptableOrUnknown(data['expires_at']!, _expiresAtMeta),
      );
    } else if (isInserting) {
      context.missing(_expiresAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TrashItemRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TrashItemRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      platform: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}platform'],
      )!,
      tags: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tags'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
      collectionName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}collection_name'],
      ),
      collectionAvailable: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}collection_available'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}deleted_at'],
      )!,
      expiresAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}expires_at'],
      )!,
    );
  }

  @override
  $TrashItemsTable createAlias(String alias) {
    return $TrashItemsTable(attachedDatabase, alias);
  }
}

class TrashItemRow extends DataClass implements Insertable<TrashItemRow> {
  final String id;
  final String title;
  final String platform;
  final String tags;
  final String? note;
  final String? collectionName;
  final int collectionAvailable;
  final String deletedAt;
  final String expiresAt;
  const TrashItemRow({
    required this.id,
    required this.title,
    required this.platform,
    required this.tags,
    this.note,
    this.collectionName,
    required this.collectionAvailable,
    required this.deletedAt,
    required this.expiresAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    map['platform'] = Variable<String>(platform);
    map['tags'] = Variable<String>(tags);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    if (!nullToAbsent || collectionName != null) {
      map['collection_name'] = Variable<String>(collectionName);
    }
    map['collection_available'] = Variable<int>(collectionAvailable);
    map['deleted_at'] = Variable<String>(deletedAt);
    map['expires_at'] = Variable<String>(expiresAt);
    return map;
  }

  TrashItemsCompanion toCompanion(bool nullToAbsent) {
    return TrashItemsCompanion(
      id: Value(id),
      title: Value(title),
      platform: Value(platform),
      tags: Value(tags),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      collectionName: collectionName == null && nullToAbsent
          ? const Value.absent()
          : Value(collectionName),
      collectionAvailable: Value(collectionAvailable),
      deletedAt: Value(deletedAt),
      expiresAt: Value(expiresAt),
    );
  }

  factory TrashItemRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TrashItemRow(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      platform: serializer.fromJson<String>(json['platform']),
      tags: serializer.fromJson<String>(json['tags']),
      note: serializer.fromJson<String?>(json['note']),
      collectionName: serializer.fromJson<String?>(json['collectionName']),
      collectionAvailable: serializer.fromJson<int>(
        json['collectionAvailable'],
      ),
      deletedAt: serializer.fromJson<String>(json['deletedAt']),
      expiresAt: serializer.fromJson<String>(json['expiresAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'platform': serializer.toJson<String>(platform),
      'tags': serializer.toJson<String>(tags),
      'note': serializer.toJson<String?>(note),
      'collectionName': serializer.toJson<String?>(collectionName),
      'collectionAvailable': serializer.toJson<int>(collectionAvailable),
      'deletedAt': serializer.toJson<String>(deletedAt),
      'expiresAt': serializer.toJson<String>(expiresAt),
    };
  }

  TrashItemRow copyWith({
    String? id,
    String? title,
    String? platform,
    String? tags,
    Value<String?> note = const Value.absent(),
    Value<String?> collectionName = const Value.absent(),
    int? collectionAvailable,
    String? deletedAt,
    String? expiresAt,
  }) => TrashItemRow(
    id: id ?? this.id,
    title: title ?? this.title,
    platform: platform ?? this.platform,
    tags: tags ?? this.tags,
    note: note.present ? note.value : this.note,
    collectionName: collectionName.present
        ? collectionName.value
        : this.collectionName,
    collectionAvailable: collectionAvailable ?? this.collectionAvailable,
    deletedAt: deletedAt ?? this.deletedAt,
    expiresAt: expiresAt ?? this.expiresAt,
  );
  TrashItemRow copyWithCompanion(TrashItemsCompanion data) {
    return TrashItemRow(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      platform: data.platform.present ? data.platform.value : this.platform,
      tags: data.tags.present ? data.tags.value : this.tags,
      note: data.note.present ? data.note.value : this.note,
      collectionName: data.collectionName.present
          ? data.collectionName.value
          : this.collectionName,
      collectionAvailable: data.collectionAvailable.present
          ? data.collectionAvailable.value
          : this.collectionAvailable,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      expiresAt: data.expiresAt.present ? data.expiresAt.value : this.expiresAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TrashItemRow(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('platform: $platform, ')
          ..write('tags: $tags, ')
          ..write('note: $note, ')
          ..write('collectionName: $collectionName, ')
          ..write('collectionAvailable: $collectionAvailable, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('expiresAt: $expiresAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    platform,
    tags,
    note,
    collectionName,
    collectionAvailable,
    deletedAt,
    expiresAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TrashItemRow &&
          other.id == this.id &&
          other.title == this.title &&
          other.platform == this.platform &&
          other.tags == this.tags &&
          other.note == this.note &&
          other.collectionName == this.collectionName &&
          other.collectionAvailable == this.collectionAvailable &&
          other.deletedAt == this.deletedAt &&
          other.expiresAt == this.expiresAt);
}

class TrashItemsCompanion extends UpdateCompanion<TrashItemRow> {
  final Value<String> id;
  final Value<String> title;
  final Value<String> platform;
  final Value<String> tags;
  final Value<String?> note;
  final Value<String?> collectionName;
  final Value<int> collectionAvailable;
  final Value<String> deletedAt;
  final Value<String> expiresAt;
  final Value<int> rowid;
  const TrashItemsCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.platform = const Value.absent(),
    this.tags = const Value.absent(),
    this.note = const Value.absent(),
    this.collectionName = const Value.absent(),
    this.collectionAvailable = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.expiresAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TrashItemsCompanion.insert({
    required String id,
    required String title,
    required String platform,
    this.tags = const Value.absent(),
    this.note = const Value.absent(),
    this.collectionName = const Value.absent(),
    this.collectionAvailable = const Value.absent(),
    required String deletedAt,
    required String expiresAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title),
       platform = Value(platform),
       deletedAt = Value(deletedAt),
       expiresAt = Value(expiresAt);
  static Insertable<TrashItemRow> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<String>? platform,
    Expression<String>? tags,
    Expression<String>? note,
    Expression<String>? collectionName,
    Expression<int>? collectionAvailable,
    Expression<String>? deletedAt,
    Expression<String>? expiresAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (platform != null) 'platform': platform,
      if (tags != null) 'tags': tags,
      if (note != null) 'note': note,
      if (collectionName != null) 'collection_name': collectionName,
      if (collectionAvailable != null)
        'collection_available': collectionAvailable,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (expiresAt != null) 'expires_at': expiresAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TrashItemsCompanion copyWith({
    Value<String>? id,
    Value<String>? title,
    Value<String>? platform,
    Value<String>? tags,
    Value<String?>? note,
    Value<String?>? collectionName,
    Value<int>? collectionAvailable,
    Value<String>? deletedAt,
    Value<String>? expiresAt,
    Value<int>? rowid,
  }) {
    return TrashItemsCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      platform: platform ?? this.platform,
      tags: tags ?? this.tags,
      note: note ?? this.note,
      collectionName: collectionName ?? this.collectionName,
      collectionAvailable: collectionAvailable ?? this.collectionAvailable,
      deletedAt: deletedAt ?? this.deletedAt,
      expiresAt: expiresAt ?? this.expiresAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (platform.present) {
      map['platform'] = Variable<String>(platform.value);
    }
    if (tags.present) {
      map['tags'] = Variable<String>(tags.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (collectionName.present) {
      map['collection_name'] = Variable<String>(collectionName.value);
    }
    if (collectionAvailable.present) {
      map['collection_available'] = Variable<int>(collectionAvailable.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<String>(deletedAt.value);
    }
    if (expiresAt.present) {
      map['expires_at'] = Variable<String>(expiresAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TrashItemsCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('platform: $platform, ')
          ..write('tags: $tags, ')
          ..write('note: $note, ')
          ..write('collectionName: $collectionName, ')
          ..write('collectionAvailable: $collectionAvailable, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TagsTable extends Tags with TableInfo<$TagsTable, TagRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TagsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<int> color = GeneratedColumn<int>(
    'color',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(defaultTagColorValue),
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, color];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tags';
  @override
  VerificationContext validateIntegrity(
    Insertable<TagRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('color')) {
      context.handle(
        _colorMeta,
        color.isAcceptableOrUnknown(data['color']!, _colorMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TagRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TagRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      color: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}color'],
      )!,
    );
  }

  @override
  $TagsTable createAlias(String alias) {
    return $TagsTable(attachedDatabase, alias);
  }
}

class TagRow extends DataClass implements Insertable<TagRow> {
  final int id;
  final String name;
  final int color;
  const TagRow({required this.id, required this.name, required this.color});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['color'] = Variable<int>(color);
    return map;
  }

  TagsCompanion toCompanion(bool nullToAbsent) {
    return TagsCompanion(id: Value(id), name: Value(name), color: Value(color));
  }

  factory TagRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TagRow(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      color: serializer.fromJson<int>(json['color']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'color': serializer.toJson<int>(color),
    };
  }

  TagRow copyWith({int? id, String? name, int? color}) => TagRow(
    id: id ?? this.id,
    name: name ?? this.name,
    color: color ?? this.color,
  );
  TagRow copyWithCompanion(TagsCompanion data) {
    return TagRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      color: data.color.present ? data.color.value : this.color,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TagRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('color: $color')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, color);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TagRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.color == this.color);
}

class TagsCompanion extends UpdateCompanion<TagRow> {
  final Value<int> id;
  final Value<String> name;
  final Value<int> color;
  const TagsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.color = const Value.absent(),
  });
  TagsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.color = const Value.absent(),
  }) : name = Value(name);
  static Insertable<TagRow> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<int>? color,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (color != null) 'color': color,
    });
  }

  TagsCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<int>? color,
  }) {
    return TagsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      color: color ?? this.color,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (color.present) {
      map['color'] = Variable<int>(color.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TagsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('color: $color')
          ..write(')'))
        .toString();
  }
}

class $SettingsTable extends Settings
    with TableInfo<$SettingsTable, SettingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<SettingRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  SettingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SettingRow(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $SettingsTable createAlias(String alias) {
    return $SettingsTable(attachedDatabase, alias);
  }
}

class SettingRow extends DataClass implements Insertable<SettingRow> {
  final String key;
  final String value;
  const SettingRow({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  SettingsCompanion toCompanion(bool nullToAbsent) {
    return SettingsCompanion(key: Value(key), value: Value(value));
  }

  factory SettingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SettingRow(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  SettingRow copyWith({String? key, String? value}) =>
      SettingRow(key: key ?? this.key, value: value ?? this.value);
  SettingRow copyWithCompanion(SettingsCompanion data) {
    return SettingRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SettingRow(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SettingRow &&
          other.key == this.key &&
          other.value == this.value);
}

class SettingsCompanion extends UpdateCompanion<SettingRow> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const SettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SettingsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<SettingRow> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SettingsCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return SettingsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PlatformValueSnapshotsTable extends PlatformValueSnapshots
    with TableInfo<$PlatformValueSnapshotsTable, PlatformValueSnapshotRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlatformValueSnapshotsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _itemIdMeta = const VerificationMeta('itemId');
  @override
  late final GeneratedColumn<String> itemId = GeneratedColumn<String>(
    'item_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fieldMeta = const VerificationMeta('field');
  @override
  late final GeneratedColumn<String> field = GeneratedColumn<String>(
    'field',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [itemId, field, value, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'platform_value_snapshot';
  @override
  VerificationContext validateIntegrity(
    Insertable<PlatformValueSnapshotRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('item_id')) {
      context.handle(
        _itemIdMeta,
        itemId.isAcceptableOrUnknown(data['item_id']!, _itemIdMeta),
      );
    } else if (isInserting) {
      context.missing(_itemIdMeta);
    }
    if (data.containsKey('field')) {
      context.handle(
        _fieldMeta,
        field.isAcceptableOrUnknown(data['field']!, _fieldMeta),
      );
    } else if (isInserting) {
      context.missing(_fieldMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {itemId, field};
  @override
  PlatformValueSnapshotRow map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PlatformValueSnapshotRow(
      itemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_id'],
      )!,
      field: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}field'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $PlatformValueSnapshotsTable createAlias(String alias) {
    return $PlatformValueSnapshotsTable(attachedDatabase, alias);
  }
}

class PlatformValueSnapshotRow extends DataClass
    implements Insertable<PlatformValueSnapshotRow> {
  final String itemId;
  final String field;
  final String? value;
  final String updatedAt;
  const PlatformValueSnapshotRow({
    required this.itemId,
    required this.field,
    this.value,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['item_id'] = Variable<String>(itemId);
    map['field'] = Variable<String>(field);
    if (!nullToAbsent || value != null) {
      map['value'] = Variable<String>(value);
    }
    map['updated_at'] = Variable<String>(updatedAt);
    return map;
  }

  PlatformValueSnapshotsCompanion toCompanion(bool nullToAbsent) {
    return PlatformValueSnapshotsCompanion(
      itemId: Value(itemId),
      field: Value(field),
      value: value == null && nullToAbsent
          ? const Value.absent()
          : Value(value),
      updatedAt: Value(updatedAt),
    );
  }

  factory PlatformValueSnapshotRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PlatformValueSnapshotRow(
      itemId: serializer.fromJson<String>(json['itemId']),
      field: serializer.fromJson<String>(json['field']),
      value: serializer.fromJson<String?>(json['value']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'itemId': serializer.toJson<String>(itemId),
      'field': serializer.toJson<String>(field),
      'value': serializer.toJson<String?>(value),
      'updatedAt': serializer.toJson<String>(updatedAt),
    };
  }

  PlatformValueSnapshotRow copyWith({
    String? itemId,
    String? field,
    Value<String?> value = const Value.absent(),
    String? updatedAt,
  }) => PlatformValueSnapshotRow(
    itemId: itemId ?? this.itemId,
    field: field ?? this.field,
    value: value.present ? value.value : this.value,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  PlatformValueSnapshotRow copyWithCompanion(
    PlatformValueSnapshotsCompanion data,
  ) {
    return PlatformValueSnapshotRow(
      itemId: data.itemId.present ? data.itemId.value : this.itemId,
      field: data.field.present ? data.field.value : this.field,
      value: data.value.present ? data.value.value : this.value,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PlatformValueSnapshotRow(')
          ..write('itemId: $itemId, ')
          ..write('field: $field, ')
          ..write('value: $value, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(itemId, field, value, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PlatformValueSnapshotRow &&
          other.itemId == this.itemId &&
          other.field == this.field &&
          other.value == this.value &&
          other.updatedAt == this.updatedAt);
}

class PlatformValueSnapshotsCompanion
    extends UpdateCompanion<PlatformValueSnapshotRow> {
  final Value<String> itemId;
  final Value<String> field;
  final Value<String?> value;
  final Value<String> updatedAt;
  final Value<int> rowid;
  const PlatformValueSnapshotsCompanion({
    this.itemId = const Value.absent(),
    this.field = const Value.absent(),
    this.value = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PlatformValueSnapshotsCompanion.insert({
    required String itemId,
    required String field,
    this.value = const Value.absent(),
    required String updatedAt,
    this.rowid = const Value.absent(),
  }) : itemId = Value(itemId),
       field = Value(field),
       updatedAt = Value(updatedAt);
  static Insertable<PlatformValueSnapshotRow> custom({
    Expression<String>? itemId,
    Expression<String>? field,
    Expression<String>? value,
    Expression<String>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (itemId != null) 'item_id': itemId,
      if (field != null) 'field': field,
      if (value != null) 'value': value,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PlatformValueSnapshotsCompanion copyWith({
    Value<String>? itemId,
    Value<String>? field,
    Value<String?>? value,
    Value<String>? updatedAt,
    Value<int>? rowid,
  }) {
    return PlatformValueSnapshotsCompanion(
      itemId: itemId ?? this.itemId,
      field: field ?? this.field,
      value: value ?? this.value,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (itemId.present) {
      map['item_id'] = Variable<String>(itemId.value);
    }
    if (field.present) {
      map['field'] = Variable<String>(field.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlatformValueSnapshotsCompanion(')
          ..write('itemId: $itemId, ')
          ..write('field: $field, ')
          ..write('value: $value, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ImportBatchesTable extends ImportBatches
    with TableInfo<$ImportBatchesTable, ImportBatchRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ImportBatchesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accountIdMeta = const VerificationMeta(
    'accountId',
  );
  @override
  late final GeneratedColumn<String> accountId = GeneratedColumn<String>(
    'account_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<String> startedAt = GeneratedColumn<String>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _finishedAtMeta = const VerificationMeta(
    'finishedAt',
  );
  @override
  late final GeneratedColumn<String> finishedAt = GeneratedColumn<String>(
    'finished_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fetchedMeta = const VerificationMeta(
    'fetched',
  );
  @override
  late final GeneratedColumn<int> fetched = GeneratedColumn<int>(
    'fetched',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _addedMeta = const VerificationMeta('added');
  @override
  late final GeneratedColumn<int> added = GeneratedColumn<int>(
    'added',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _updatedMeta = const VerificationMeta(
    'updated',
  );
  @override
  late final GeneratedColumn<int> updated = GeneratedColumn<int>(
    'updated',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _skippedMeta = const VerificationMeta(
    'skipped',
  );
  @override
  late final GeneratedColumn<int> skipped = GeneratedColumn<int>(
    'skipped',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _failedMeta = const VerificationMeta('failed');
  @override
  late final GeneratedColumn<int> failed = GeneratedColumn<int>(
    'failed',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _truncatedMeta = const VerificationMeta(
    'truncated',
  );
  @override
  late final GeneratedColumn<int> truncated = GeneratedColumn<int>(
    'truncated',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _errorCodeMeta = const VerificationMeta(
    'errorCode',
  );
  @override
  late final GeneratedColumn<String> errorCode = GeneratedColumn<String>(
    'error_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _errorMessageMeta = const VerificationMeta(
    'errorMessage',
  );
  @override
  late final GeneratedColumn<String> errorMessage = GeneratedColumn<String>(
    'error_message',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _skippedIncompleteMeta = const VerificationMeta(
    'skippedIncomplete',
  );
  @override
  late final GeneratedColumn<int> skippedIncomplete = GeneratedColumn<int>(
    'skipped_incomplete',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _skippedDuplicateMeta = const VerificationMeta(
    'skippedDuplicate',
  );
  @override
  late final GeneratedColumn<int> skippedDuplicate = GeneratedColumn<int>(
    'skipped_duplicate',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    kind,
    accountId,
    startedAt,
    finishedAt,
    status,
    fetched,
    added,
    updated,
    skipped,
    failed,
    truncated,
    errorCode,
    errorMessage,
    skippedIncomplete,
    skippedDuplicate,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'import_batches';
  @override
  VerificationContext validateIntegrity(
    Insertable<ImportBatchRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('account_id')) {
      context.handle(
        _accountIdMeta,
        accountId.isAcceptableOrUnknown(data['account_id']!, _accountIdMeta),
      );
    } else if (isInserting) {
      context.missing(_accountIdMeta);
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('finished_at')) {
      context.handle(
        _finishedAtMeta,
        finishedAt.isAcceptableOrUnknown(data['finished_at']!, _finishedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_finishedAtMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('fetched')) {
      context.handle(
        _fetchedMeta,
        fetched.isAcceptableOrUnknown(data['fetched']!, _fetchedMeta),
      );
    }
    if (data.containsKey('added')) {
      context.handle(
        _addedMeta,
        added.isAcceptableOrUnknown(data['added']!, _addedMeta),
      );
    }
    if (data.containsKey('updated')) {
      context.handle(
        _updatedMeta,
        updated.isAcceptableOrUnknown(data['updated']!, _updatedMeta),
      );
    }
    if (data.containsKey('skipped')) {
      context.handle(
        _skippedMeta,
        skipped.isAcceptableOrUnknown(data['skipped']!, _skippedMeta),
      );
    }
    if (data.containsKey('failed')) {
      context.handle(
        _failedMeta,
        failed.isAcceptableOrUnknown(data['failed']!, _failedMeta),
      );
    }
    if (data.containsKey('truncated')) {
      context.handle(
        _truncatedMeta,
        truncated.isAcceptableOrUnknown(data['truncated']!, _truncatedMeta),
      );
    }
    if (data.containsKey('error_code')) {
      context.handle(
        _errorCodeMeta,
        errorCode.isAcceptableOrUnknown(data['error_code']!, _errorCodeMeta),
      );
    }
    if (data.containsKey('error_message')) {
      context.handle(
        _errorMessageMeta,
        errorMessage.isAcceptableOrUnknown(
          data['error_message']!,
          _errorMessageMeta,
        ),
      );
    }
    if (data.containsKey('skipped_incomplete')) {
      context.handle(
        _skippedIncompleteMeta,
        skippedIncomplete.isAcceptableOrUnknown(
          data['skipped_incomplete']!,
          _skippedIncompleteMeta,
        ),
      );
    }
    if (data.containsKey('skipped_duplicate')) {
      context.handle(
        _skippedDuplicateMeta,
        skippedDuplicate.isAcceptableOrUnknown(
          data['skipped_duplicate']!,
          _skippedDuplicateMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ImportBatchRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ImportBatchRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      accountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_id'],
      )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}started_at'],
      )!,
      finishedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}finished_at'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      fetched: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fetched'],
      )!,
      added: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}added'],
      )!,
      updated: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated'],
      )!,
      skipped: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}skipped'],
      )!,
      failed: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}failed'],
      )!,
      truncated: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}truncated'],
      )!,
      errorCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error_code'],
      ),
      errorMessage: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error_message'],
      ),
      skippedIncomplete: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}skipped_incomplete'],
      )!,
      skippedDuplicate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}skipped_duplicate'],
      )!,
    );
  }

  @override
  $ImportBatchesTable createAlias(String alias) {
    return $ImportBatchesTable(attachedDatabase, alias);
  }
}

class ImportBatchRow extends DataClass implements Insertable<ImportBatchRow> {
  final String id;
  final String kind;
  final String accountId;
  final String startedAt;
  final String finishedAt;
  final String status;
  final int fetched;
  final int added;
  final int updated;
  final int skipped;
  final int failed;
  final int truncated;
  final String? errorCode;
  final String? errorMessage;
  final int skippedIncomplete;
  final int skippedDuplicate;
  const ImportBatchRow({
    required this.id,
    required this.kind,
    required this.accountId,
    required this.startedAt,
    required this.finishedAt,
    required this.status,
    required this.fetched,
    required this.added,
    required this.updated,
    required this.skipped,
    required this.failed,
    required this.truncated,
    this.errorCode,
    this.errorMessage,
    required this.skippedIncomplete,
    required this.skippedDuplicate,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['kind'] = Variable<String>(kind);
    map['account_id'] = Variable<String>(accountId);
    map['started_at'] = Variable<String>(startedAt);
    map['finished_at'] = Variable<String>(finishedAt);
    map['status'] = Variable<String>(status);
    map['fetched'] = Variable<int>(fetched);
    map['added'] = Variable<int>(added);
    map['updated'] = Variable<int>(updated);
    map['skipped'] = Variable<int>(skipped);
    map['failed'] = Variable<int>(failed);
    map['truncated'] = Variable<int>(truncated);
    if (!nullToAbsent || errorCode != null) {
      map['error_code'] = Variable<String>(errorCode);
    }
    if (!nullToAbsent || errorMessage != null) {
      map['error_message'] = Variable<String>(errorMessage);
    }
    map['skipped_incomplete'] = Variable<int>(skippedIncomplete);
    map['skipped_duplicate'] = Variable<int>(skippedDuplicate);
    return map;
  }

  ImportBatchesCompanion toCompanion(bool nullToAbsent) {
    return ImportBatchesCompanion(
      id: Value(id),
      kind: Value(kind),
      accountId: Value(accountId),
      startedAt: Value(startedAt),
      finishedAt: Value(finishedAt),
      status: Value(status),
      fetched: Value(fetched),
      added: Value(added),
      updated: Value(updated),
      skipped: Value(skipped),
      failed: Value(failed),
      truncated: Value(truncated),
      errorCode: errorCode == null && nullToAbsent
          ? const Value.absent()
          : Value(errorCode),
      errorMessage: errorMessage == null && nullToAbsent
          ? const Value.absent()
          : Value(errorMessage),
      skippedIncomplete: Value(skippedIncomplete),
      skippedDuplicate: Value(skippedDuplicate),
    );
  }

  factory ImportBatchRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ImportBatchRow(
      id: serializer.fromJson<String>(json['id']),
      kind: serializer.fromJson<String>(json['kind']),
      accountId: serializer.fromJson<String>(json['accountId']),
      startedAt: serializer.fromJson<String>(json['startedAt']),
      finishedAt: serializer.fromJson<String>(json['finishedAt']),
      status: serializer.fromJson<String>(json['status']),
      fetched: serializer.fromJson<int>(json['fetched']),
      added: serializer.fromJson<int>(json['added']),
      updated: serializer.fromJson<int>(json['updated']),
      skipped: serializer.fromJson<int>(json['skipped']),
      failed: serializer.fromJson<int>(json['failed']),
      truncated: serializer.fromJson<int>(json['truncated']),
      errorCode: serializer.fromJson<String?>(json['errorCode']),
      errorMessage: serializer.fromJson<String?>(json['errorMessage']),
      skippedIncomplete: serializer.fromJson<int>(json['skippedIncomplete']),
      skippedDuplicate: serializer.fromJson<int>(json['skippedDuplicate']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'kind': serializer.toJson<String>(kind),
      'accountId': serializer.toJson<String>(accountId),
      'startedAt': serializer.toJson<String>(startedAt),
      'finishedAt': serializer.toJson<String>(finishedAt),
      'status': serializer.toJson<String>(status),
      'fetched': serializer.toJson<int>(fetched),
      'added': serializer.toJson<int>(added),
      'updated': serializer.toJson<int>(updated),
      'skipped': serializer.toJson<int>(skipped),
      'failed': serializer.toJson<int>(failed),
      'truncated': serializer.toJson<int>(truncated),
      'errorCode': serializer.toJson<String?>(errorCode),
      'errorMessage': serializer.toJson<String?>(errorMessage),
      'skippedIncomplete': serializer.toJson<int>(skippedIncomplete),
      'skippedDuplicate': serializer.toJson<int>(skippedDuplicate),
    };
  }

  ImportBatchRow copyWith({
    String? id,
    String? kind,
    String? accountId,
    String? startedAt,
    String? finishedAt,
    String? status,
    int? fetched,
    int? added,
    int? updated,
    int? skipped,
    int? failed,
    int? truncated,
    Value<String?> errorCode = const Value.absent(),
    Value<String?> errorMessage = const Value.absent(),
    int? skippedIncomplete,
    int? skippedDuplicate,
  }) => ImportBatchRow(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    accountId: accountId ?? this.accountId,
    startedAt: startedAt ?? this.startedAt,
    finishedAt: finishedAt ?? this.finishedAt,
    status: status ?? this.status,
    fetched: fetched ?? this.fetched,
    added: added ?? this.added,
    updated: updated ?? this.updated,
    skipped: skipped ?? this.skipped,
    failed: failed ?? this.failed,
    truncated: truncated ?? this.truncated,
    errorCode: errorCode.present ? errorCode.value : this.errorCode,
    errorMessage: errorMessage.present ? errorMessage.value : this.errorMessage,
    skippedIncomplete: skippedIncomplete ?? this.skippedIncomplete,
    skippedDuplicate: skippedDuplicate ?? this.skippedDuplicate,
  );
  ImportBatchRow copyWithCompanion(ImportBatchesCompanion data) {
    return ImportBatchRow(
      id: data.id.present ? data.id.value : this.id,
      kind: data.kind.present ? data.kind.value : this.kind,
      accountId: data.accountId.present ? data.accountId.value : this.accountId,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      finishedAt: data.finishedAt.present
          ? data.finishedAt.value
          : this.finishedAt,
      status: data.status.present ? data.status.value : this.status,
      fetched: data.fetched.present ? data.fetched.value : this.fetched,
      added: data.added.present ? data.added.value : this.added,
      updated: data.updated.present ? data.updated.value : this.updated,
      skipped: data.skipped.present ? data.skipped.value : this.skipped,
      failed: data.failed.present ? data.failed.value : this.failed,
      truncated: data.truncated.present ? data.truncated.value : this.truncated,
      errorCode: data.errorCode.present ? data.errorCode.value : this.errorCode,
      errorMessage: data.errorMessage.present
          ? data.errorMessage.value
          : this.errorMessage,
      skippedIncomplete: data.skippedIncomplete.present
          ? data.skippedIncomplete.value
          : this.skippedIncomplete,
      skippedDuplicate: data.skippedDuplicate.present
          ? data.skippedDuplicate.value
          : this.skippedDuplicate,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ImportBatchRow(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('accountId: $accountId, ')
          ..write('startedAt: $startedAt, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('status: $status, ')
          ..write('fetched: $fetched, ')
          ..write('added: $added, ')
          ..write('updated: $updated, ')
          ..write('skipped: $skipped, ')
          ..write('failed: $failed, ')
          ..write('truncated: $truncated, ')
          ..write('errorCode: $errorCode, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('skippedIncomplete: $skippedIncomplete, ')
          ..write('skippedDuplicate: $skippedDuplicate')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    kind,
    accountId,
    startedAt,
    finishedAt,
    status,
    fetched,
    added,
    updated,
    skipped,
    failed,
    truncated,
    errorCode,
    errorMessage,
    skippedIncomplete,
    skippedDuplicate,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ImportBatchRow &&
          other.id == this.id &&
          other.kind == this.kind &&
          other.accountId == this.accountId &&
          other.startedAt == this.startedAt &&
          other.finishedAt == this.finishedAt &&
          other.status == this.status &&
          other.fetched == this.fetched &&
          other.added == this.added &&
          other.updated == this.updated &&
          other.skipped == this.skipped &&
          other.failed == this.failed &&
          other.truncated == this.truncated &&
          other.errorCode == this.errorCode &&
          other.errorMessage == this.errorMessage &&
          other.skippedIncomplete == this.skippedIncomplete &&
          other.skippedDuplicate == this.skippedDuplicate);
}

class ImportBatchesCompanion extends UpdateCompanion<ImportBatchRow> {
  final Value<String> id;
  final Value<String> kind;
  final Value<String> accountId;
  final Value<String> startedAt;
  final Value<String> finishedAt;
  final Value<String> status;
  final Value<int> fetched;
  final Value<int> added;
  final Value<int> updated;
  final Value<int> skipped;
  final Value<int> failed;
  final Value<int> truncated;
  final Value<String?> errorCode;
  final Value<String?> errorMessage;
  final Value<int> skippedIncomplete;
  final Value<int> skippedDuplicate;
  final Value<int> rowid;
  const ImportBatchesCompanion({
    this.id = const Value.absent(),
    this.kind = const Value.absent(),
    this.accountId = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.finishedAt = const Value.absent(),
    this.status = const Value.absent(),
    this.fetched = const Value.absent(),
    this.added = const Value.absent(),
    this.updated = const Value.absent(),
    this.skipped = const Value.absent(),
    this.failed = const Value.absent(),
    this.truncated = const Value.absent(),
    this.errorCode = const Value.absent(),
    this.errorMessage = const Value.absent(),
    this.skippedIncomplete = const Value.absent(),
    this.skippedDuplicate = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ImportBatchesCompanion.insert({
    required String id,
    required String kind,
    required String accountId,
    required String startedAt,
    required String finishedAt,
    required String status,
    this.fetched = const Value.absent(),
    this.added = const Value.absent(),
    this.updated = const Value.absent(),
    this.skipped = const Value.absent(),
    this.failed = const Value.absent(),
    this.truncated = const Value.absent(),
    this.errorCode = const Value.absent(),
    this.errorMessage = const Value.absent(),
    this.skippedIncomplete = const Value.absent(),
    this.skippedDuplicate = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       kind = Value(kind),
       accountId = Value(accountId),
       startedAt = Value(startedAt),
       finishedAt = Value(finishedAt),
       status = Value(status);
  static Insertable<ImportBatchRow> custom({
    Expression<String>? id,
    Expression<String>? kind,
    Expression<String>? accountId,
    Expression<String>? startedAt,
    Expression<String>? finishedAt,
    Expression<String>? status,
    Expression<int>? fetched,
    Expression<int>? added,
    Expression<int>? updated,
    Expression<int>? skipped,
    Expression<int>? failed,
    Expression<int>? truncated,
    Expression<String>? errorCode,
    Expression<String>? errorMessage,
    Expression<int>? skippedIncomplete,
    Expression<int>? skippedDuplicate,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (kind != null) 'kind': kind,
      if (accountId != null) 'account_id': accountId,
      if (startedAt != null) 'started_at': startedAt,
      if (finishedAt != null) 'finished_at': finishedAt,
      if (status != null) 'status': status,
      if (fetched != null) 'fetched': fetched,
      if (added != null) 'added': added,
      if (updated != null) 'updated': updated,
      if (skipped != null) 'skipped': skipped,
      if (failed != null) 'failed': failed,
      if (truncated != null) 'truncated': truncated,
      if (errorCode != null) 'error_code': errorCode,
      if (errorMessage != null) 'error_message': errorMessage,
      if (skippedIncomplete != null) 'skipped_incomplete': skippedIncomplete,
      if (skippedDuplicate != null) 'skipped_duplicate': skippedDuplicate,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ImportBatchesCompanion copyWith({
    Value<String>? id,
    Value<String>? kind,
    Value<String>? accountId,
    Value<String>? startedAt,
    Value<String>? finishedAt,
    Value<String>? status,
    Value<int>? fetched,
    Value<int>? added,
    Value<int>? updated,
    Value<int>? skipped,
    Value<int>? failed,
    Value<int>? truncated,
    Value<String?>? errorCode,
    Value<String?>? errorMessage,
    Value<int>? skippedIncomplete,
    Value<int>? skippedDuplicate,
    Value<int>? rowid,
  }) {
    return ImportBatchesCompanion(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      accountId: accountId ?? this.accountId,
      startedAt: startedAt ?? this.startedAt,
      finishedAt: finishedAt ?? this.finishedAt,
      status: status ?? this.status,
      fetched: fetched ?? this.fetched,
      added: added ?? this.added,
      updated: updated ?? this.updated,
      skipped: skipped ?? this.skipped,
      failed: failed ?? this.failed,
      truncated: truncated ?? this.truncated,
      errorCode: errorCode ?? this.errorCode,
      errorMessage: errorMessage ?? this.errorMessage,
      skippedIncomplete: skippedIncomplete ?? this.skippedIncomplete,
      skippedDuplicate: skippedDuplicate ?? this.skippedDuplicate,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (accountId.present) {
      map['account_id'] = Variable<String>(accountId.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<String>(startedAt.value);
    }
    if (finishedAt.present) {
      map['finished_at'] = Variable<String>(finishedAt.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (fetched.present) {
      map['fetched'] = Variable<int>(fetched.value);
    }
    if (added.present) {
      map['added'] = Variable<int>(added.value);
    }
    if (updated.present) {
      map['updated'] = Variable<int>(updated.value);
    }
    if (skipped.present) {
      map['skipped'] = Variable<int>(skipped.value);
    }
    if (failed.present) {
      map['failed'] = Variable<int>(failed.value);
    }
    if (truncated.present) {
      map['truncated'] = Variable<int>(truncated.value);
    }
    if (errorCode.present) {
      map['error_code'] = Variable<String>(errorCode.value);
    }
    if (errorMessage.present) {
      map['error_message'] = Variable<String>(errorMessage.value);
    }
    if (skippedIncomplete.present) {
      map['skipped_incomplete'] = Variable<int>(skippedIncomplete.value);
    }
    if (skippedDuplicate.present) {
      map['skipped_duplicate'] = Variable<int>(skippedDuplicate.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ImportBatchesCompanion(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('accountId: $accountId, ')
          ..write('startedAt: $startedAt, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('status: $status, ')
          ..write('fetched: $fetched, ')
          ..write('added: $added, ')
          ..write('updated: $updated, ')
          ..write('skipped: $skipped, ')
          ..write('failed: $failed, ')
          ..write('truncated: $truncated, ')
          ..write('errorCode: $errorCode, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('skippedIncomplete: $skippedIncomplete, ')
          ..write('skippedDuplicate: $skippedDuplicate, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CollectionsTable extends Collections
    with TableInfo<$CollectionsTable, CollectionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CollectionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, description, sortOrder];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'collections';
  @override
  VerificationContext validateIntegrity(
    Insertable<CollectionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CollectionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CollectionRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $CollectionsTable createAlias(String alias) {
    return $CollectionsTable(attachedDatabase, alias);
  }
}

class CollectionRow extends DataClass implements Insertable<CollectionRow> {
  final String id;
  final String name;
  final String? description;
  final int sortOrder;
  const CollectionRow({
    required this.id,
    required this.name,
    this.description,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  CollectionsCompanion toCompanion(bool nullToAbsent) {
    return CollectionsCompanion(
      id: Value(id),
      name: Value(name),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      sortOrder: Value(sortOrder),
    );
  }

  factory CollectionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CollectionRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      description: serializer.fromJson<String?>(json['description']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'description': serializer.toJson<String?>(description),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  CollectionRow copyWith({
    String? id,
    String? name,
    Value<String?> description = const Value.absent(),
    int? sortOrder,
  }) => CollectionRow(
    id: id ?? this.id,
    name: name ?? this.name,
    description: description.present ? description.value : this.description,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  CollectionRow copyWithCompanion(CollectionsCompanion data) {
    return CollectionRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      description: data.description.present
          ? data.description.value
          : this.description,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CollectionRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, description, sortOrder);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CollectionRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.description == this.description &&
          other.sortOrder == this.sortOrder);
}

class CollectionsCompanion extends UpdateCompanion<CollectionRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String?> description;
  final Value<int> sortOrder;
  final Value<int> rowid;
  const CollectionsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.description = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CollectionsCompanion.insert({
    required String id,
    required String name,
    this.description = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name);
  static Insertable<CollectionRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? description,
    Expression<int>? sortOrder,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (description != null) 'description': description,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CollectionsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String?>? description,
    Value<int>? sortOrder,
    Value<int>? rowid,
  }) {
    return CollectionsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      sortOrder: sortOrder ?? this.sortOrder,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CollectionsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CollectionItemsTable extends CollectionItems
    with TableInfo<$CollectionItemsTable, CollectionItemRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CollectionItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _collectionIdMeta = const VerificationMeta(
    'collectionId',
  );
  @override
  late final GeneratedColumn<String> collectionId = GeneratedColumn<String>(
    'collection_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemIdMeta = const VerificationMeta('itemId');
  @override
  late final GeneratedColumn<String> itemId = GeneratedColumn<String>(
    'item_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [collectionId, itemId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'collection_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<CollectionItemRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('collection_id')) {
      context.handle(
        _collectionIdMeta,
        collectionId.isAcceptableOrUnknown(
          data['collection_id']!,
          _collectionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_collectionIdMeta);
    }
    if (data.containsKey('item_id')) {
      context.handle(
        _itemIdMeta,
        itemId.isAcceptableOrUnknown(data['item_id']!, _itemIdMeta),
      );
    } else if (isInserting) {
      context.missing(_itemIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {collectionId, itemId};
  @override
  CollectionItemRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CollectionItemRow(
      collectionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}collection_id'],
      )!,
      itemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_id'],
      )!,
    );
  }

  @override
  $CollectionItemsTable createAlias(String alias) {
    return $CollectionItemsTable(attachedDatabase, alias);
  }
}

class CollectionItemRow extends DataClass
    implements Insertable<CollectionItemRow> {
  final String collectionId;
  final String itemId;
  const CollectionItemRow({required this.collectionId, required this.itemId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['collection_id'] = Variable<String>(collectionId);
    map['item_id'] = Variable<String>(itemId);
    return map;
  }

  CollectionItemsCompanion toCompanion(bool nullToAbsent) {
    return CollectionItemsCompanion(
      collectionId: Value(collectionId),
      itemId: Value(itemId),
    );
  }

  factory CollectionItemRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CollectionItemRow(
      collectionId: serializer.fromJson<String>(json['collectionId']),
      itemId: serializer.fromJson<String>(json['itemId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'collectionId': serializer.toJson<String>(collectionId),
      'itemId': serializer.toJson<String>(itemId),
    };
  }

  CollectionItemRow copyWith({String? collectionId, String? itemId}) =>
      CollectionItemRow(
        collectionId: collectionId ?? this.collectionId,
        itemId: itemId ?? this.itemId,
      );
  CollectionItemRow copyWithCompanion(CollectionItemsCompanion data) {
    return CollectionItemRow(
      collectionId: data.collectionId.present
          ? data.collectionId.value
          : this.collectionId,
      itemId: data.itemId.present ? data.itemId.value : this.itemId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CollectionItemRow(')
          ..write('collectionId: $collectionId, ')
          ..write('itemId: $itemId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(collectionId, itemId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CollectionItemRow &&
          other.collectionId == this.collectionId &&
          other.itemId == this.itemId);
}

class CollectionItemsCompanion extends UpdateCompanion<CollectionItemRow> {
  final Value<String> collectionId;
  final Value<String> itemId;
  final Value<int> rowid;
  const CollectionItemsCompanion({
    this.collectionId = const Value.absent(),
    this.itemId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CollectionItemsCompanion.insert({
    required String collectionId,
    required String itemId,
    this.rowid = const Value.absent(),
  }) : collectionId = Value(collectionId),
       itemId = Value(itemId);
  static Insertable<CollectionItemRow> custom({
    Expression<String>? collectionId,
    Expression<String>? itemId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (collectionId != null) 'collection_id': collectionId,
      if (itemId != null) 'item_id': itemId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CollectionItemsCompanion copyWith({
    Value<String>? collectionId,
    Value<String>? itemId,
    Value<int>? rowid,
  }) {
    return CollectionItemsCompanion(
      collectionId: collectionId ?? this.collectionId,
      itemId: itemId ?? this.itemId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (collectionId.present) {
      map['collection_id'] = Variable<String>(collectionId.value);
    }
    if (itemId.present) {
      map['item_id'] = Variable<String>(itemId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CollectionItemsCompanion(')
          ..write('collectionId: $collectionId, ')
          ..write('itemId: $itemId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ItemContentsTable extends ItemContents
    with TableInfo<$ItemContentsTable, ItemContentRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ItemContentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _itemIdMeta = const VerificationMeta('itemId');
  @override
  late final GeneratedColumn<String> itemId = GeneratedColumn<String>(
    'item_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _platformMeta = const VerificationMeta(
    'platform',
  );
  @override
  late final GeneratedColumn<String> platform = GeneratedColumn<String>(
    'platform',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentTypeMeta = const VerificationMeta(
    'contentType',
  );
  @override
  late final GeneratedColumn<String> contentType = GeneratedColumn<String>(
    'content_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fetchedAtMeta = const VerificationMeta(
    'fetchedAt',
  );
  @override
  late final GeneratedColumn<String> fetchedAt = GeneratedColumn<String>(
    'fetched_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentStatusMeta = const VerificationMeta(
    'contentStatus',
  );
  @override
  late final GeneratedColumn<String> contentStatus = GeneratedColumn<String>(
    'content_status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    itemId,
    platform,
    contentType,
    title,
    payloadJson,
    fetchedAt,
    contentStatus,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'item_content';
  @override
  VerificationContext validateIntegrity(
    Insertable<ItemContentRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('item_id')) {
      context.handle(
        _itemIdMeta,
        itemId.isAcceptableOrUnknown(data['item_id']!, _itemIdMeta),
      );
    } else if (isInserting) {
      context.missing(_itemIdMeta);
    }
    if (data.containsKey('platform')) {
      context.handle(
        _platformMeta,
        platform.isAcceptableOrUnknown(data['platform']!, _platformMeta),
      );
    } else if (isInserting) {
      context.missing(_platformMeta);
    }
    if (data.containsKey('content_type')) {
      context.handle(
        _contentTypeMeta,
        contentType.isAcceptableOrUnknown(
          data['content_type']!,
          _contentTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_contentTypeMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('fetched_at')) {
      context.handle(
        _fetchedAtMeta,
        fetchedAt.isAcceptableOrUnknown(data['fetched_at']!, _fetchedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_fetchedAtMeta);
    }
    if (data.containsKey('content_status')) {
      context.handle(
        _contentStatusMeta,
        contentStatus.isAcceptableOrUnknown(
          data['content_status']!,
          _contentStatusMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_contentStatusMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {itemId};
  @override
  ItemContentRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ItemContentRow(
      itemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_id'],
      )!,
      platform: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}platform'],
      )!,
      contentType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_type'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      ),
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      fetchedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}fetched_at'],
      )!,
      contentStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_status'],
      )!,
    );
  }

  @override
  $ItemContentsTable createAlias(String alias) {
    return $ItemContentsTable(attachedDatabase, alias);
  }
}

class ItemContentRow extends DataClass implements Insertable<ItemContentRow> {
  final String itemId;
  final String platform;
  final String contentType;
  final String? title;
  final String payloadJson;
  final String fetchedAt;
  final String contentStatus;
  const ItemContentRow({
    required this.itemId,
    required this.platform,
    required this.contentType,
    this.title,
    required this.payloadJson,
    required this.fetchedAt,
    required this.contentStatus,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['item_id'] = Variable<String>(itemId);
    map['platform'] = Variable<String>(platform);
    map['content_type'] = Variable<String>(contentType);
    if (!nullToAbsent || title != null) {
      map['title'] = Variable<String>(title);
    }
    map['payload_json'] = Variable<String>(payloadJson);
    map['fetched_at'] = Variable<String>(fetchedAt);
    map['content_status'] = Variable<String>(contentStatus);
    return map;
  }

  ItemContentsCompanion toCompanion(bool nullToAbsent) {
    return ItemContentsCompanion(
      itemId: Value(itemId),
      platform: Value(platform),
      contentType: Value(contentType),
      title: title == null && nullToAbsent
          ? const Value.absent()
          : Value(title),
      payloadJson: Value(payloadJson),
      fetchedAt: Value(fetchedAt),
      contentStatus: Value(contentStatus),
    );
  }

  factory ItemContentRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ItemContentRow(
      itemId: serializer.fromJson<String>(json['itemId']),
      platform: serializer.fromJson<String>(json['platform']),
      contentType: serializer.fromJson<String>(json['contentType']),
      title: serializer.fromJson<String?>(json['title']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      fetchedAt: serializer.fromJson<String>(json['fetchedAt']),
      contentStatus: serializer.fromJson<String>(json['contentStatus']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'itemId': serializer.toJson<String>(itemId),
      'platform': serializer.toJson<String>(platform),
      'contentType': serializer.toJson<String>(contentType),
      'title': serializer.toJson<String?>(title),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'fetchedAt': serializer.toJson<String>(fetchedAt),
      'contentStatus': serializer.toJson<String>(contentStatus),
    };
  }

  ItemContentRow copyWith({
    String? itemId,
    String? platform,
    String? contentType,
    Value<String?> title = const Value.absent(),
    String? payloadJson,
    String? fetchedAt,
    String? contentStatus,
  }) => ItemContentRow(
    itemId: itemId ?? this.itemId,
    platform: platform ?? this.platform,
    contentType: contentType ?? this.contentType,
    title: title.present ? title.value : this.title,
    payloadJson: payloadJson ?? this.payloadJson,
    fetchedAt: fetchedAt ?? this.fetchedAt,
    contentStatus: contentStatus ?? this.contentStatus,
  );
  ItemContentRow copyWithCompanion(ItemContentsCompanion data) {
    return ItemContentRow(
      itemId: data.itemId.present ? data.itemId.value : this.itemId,
      platform: data.platform.present ? data.platform.value : this.platform,
      contentType: data.contentType.present
          ? data.contentType.value
          : this.contentType,
      title: data.title.present ? data.title.value : this.title,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      fetchedAt: data.fetchedAt.present ? data.fetchedAt.value : this.fetchedAt,
      contentStatus: data.contentStatus.present
          ? data.contentStatus.value
          : this.contentStatus,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ItemContentRow(')
          ..write('itemId: $itemId, ')
          ..write('platform: $platform, ')
          ..write('contentType: $contentType, ')
          ..write('title: $title, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('fetchedAt: $fetchedAt, ')
          ..write('contentStatus: $contentStatus')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    itemId,
    platform,
    contentType,
    title,
    payloadJson,
    fetchedAt,
    contentStatus,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ItemContentRow &&
          other.itemId == this.itemId &&
          other.platform == this.platform &&
          other.contentType == this.contentType &&
          other.title == this.title &&
          other.payloadJson == this.payloadJson &&
          other.fetchedAt == this.fetchedAt &&
          other.contentStatus == this.contentStatus);
}

class ItemContentsCompanion extends UpdateCompanion<ItemContentRow> {
  final Value<String> itemId;
  final Value<String> platform;
  final Value<String> contentType;
  final Value<String?> title;
  final Value<String> payloadJson;
  final Value<String> fetchedAt;
  final Value<String> contentStatus;
  final Value<int> rowid;
  const ItemContentsCompanion({
    this.itemId = const Value.absent(),
    this.platform = const Value.absent(),
    this.contentType = const Value.absent(),
    this.title = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.fetchedAt = const Value.absent(),
    this.contentStatus = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ItemContentsCompanion.insert({
    required String itemId,
    required String platform,
    required String contentType,
    this.title = const Value.absent(),
    required String payloadJson,
    required String fetchedAt,
    required String contentStatus,
    this.rowid = const Value.absent(),
  }) : itemId = Value(itemId),
       platform = Value(platform),
       contentType = Value(contentType),
       payloadJson = Value(payloadJson),
       fetchedAt = Value(fetchedAt),
       contentStatus = Value(contentStatus);
  static Insertable<ItemContentRow> custom({
    Expression<String>? itemId,
    Expression<String>? platform,
    Expression<String>? contentType,
    Expression<String>? title,
    Expression<String>? payloadJson,
    Expression<String>? fetchedAt,
    Expression<String>? contentStatus,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (itemId != null) 'item_id': itemId,
      if (platform != null) 'platform': platform,
      if (contentType != null) 'content_type': contentType,
      if (title != null) 'title': title,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (fetchedAt != null) 'fetched_at': fetchedAt,
      if (contentStatus != null) 'content_status': contentStatus,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ItemContentsCompanion copyWith({
    Value<String>? itemId,
    Value<String>? platform,
    Value<String>? contentType,
    Value<String?>? title,
    Value<String>? payloadJson,
    Value<String>? fetchedAt,
    Value<String>? contentStatus,
    Value<int>? rowid,
  }) {
    return ItemContentsCompanion(
      itemId: itemId ?? this.itemId,
      platform: platform ?? this.platform,
      contentType: contentType ?? this.contentType,
      title: title ?? this.title,
      payloadJson: payloadJson ?? this.payloadJson,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      contentStatus: contentStatus ?? this.contentStatus,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (itemId.present) {
      map['item_id'] = Variable<String>(itemId.value);
    }
    if (platform.present) {
      map['platform'] = Variable<String>(platform.value);
    }
    if (contentType.present) {
      map['content_type'] = Variable<String>(contentType.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (fetchedAt.present) {
      map['fetched_at'] = Variable<String>(fetchedAt.value);
    }
    if (contentStatus.present) {
      map['content_status'] = Variable<String>(contentStatus.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ItemContentsCompanion(')
          ..write('itemId: $itemId, ')
          ..write('platform: $platform, ')
          ..write('contentType: $contentType, ')
          ..write('title: $title, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('fetchedAt: $fetchedAt, ')
          ..write('contentStatus: $contentStatus, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DismissedSyncFoldersTable extends DismissedSyncFolders
    with TableInfo<$DismissedSyncFoldersTable, DismissedSyncFolderRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DismissedSyncFoldersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _platformMeta = const VerificationMeta(
    'platform',
  );
  @override
  late final GeneratedColumn<String> platform = GeneratedColumn<String>(
    'platform',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _folderIdMeta = const VerificationMeta(
    'folderId',
  );
  @override
  late final GeneratedColumn<String> folderId = GeneratedColumn<String>(
    'folder_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [platform, folderId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'dismissed_sync_folders';
  @override
  VerificationContext validateIntegrity(
    Insertable<DismissedSyncFolderRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('platform')) {
      context.handle(
        _platformMeta,
        platform.isAcceptableOrUnknown(data['platform']!, _platformMeta),
      );
    } else if (isInserting) {
      context.missing(_platformMeta);
    }
    if (data.containsKey('folder_id')) {
      context.handle(
        _folderIdMeta,
        folderId.isAcceptableOrUnknown(data['folder_id']!, _folderIdMeta),
      );
    } else if (isInserting) {
      context.missing(_folderIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {platform, folderId};
  @override
  DismissedSyncFolderRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DismissedSyncFolderRow(
      platform: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}platform'],
      )!,
      folderId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}folder_id'],
      )!,
    );
  }

  @override
  $DismissedSyncFoldersTable createAlias(String alias) {
    return $DismissedSyncFoldersTable(attachedDatabase, alias);
  }
}

class DismissedSyncFolderRow extends DataClass
    implements Insertable<DismissedSyncFolderRow> {
  final String platform;
  final String folderId;
  const DismissedSyncFolderRow({
    required this.platform,
    required this.folderId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['platform'] = Variable<String>(platform);
    map['folder_id'] = Variable<String>(folderId);
    return map;
  }

  DismissedSyncFoldersCompanion toCompanion(bool nullToAbsent) {
    return DismissedSyncFoldersCompanion(
      platform: Value(platform),
      folderId: Value(folderId),
    );
  }

  factory DismissedSyncFolderRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DismissedSyncFolderRow(
      platform: serializer.fromJson<String>(json['platform']),
      folderId: serializer.fromJson<String>(json['folderId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'platform': serializer.toJson<String>(platform),
      'folderId': serializer.toJson<String>(folderId),
    };
  }

  DismissedSyncFolderRow copyWith({String? platform, String? folderId}) =>
      DismissedSyncFolderRow(
        platform: platform ?? this.platform,
        folderId: folderId ?? this.folderId,
      );
  DismissedSyncFolderRow copyWithCompanion(DismissedSyncFoldersCompanion data) {
    return DismissedSyncFolderRow(
      platform: data.platform.present ? data.platform.value : this.platform,
      folderId: data.folderId.present ? data.folderId.value : this.folderId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DismissedSyncFolderRow(')
          ..write('platform: $platform, ')
          ..write('folderId: $folderId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(platform, folderId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DismissedSyncFolderRow &&
          other.platform == this.platform &&
          other.folderId == this.folderId);
}

class DismissedSyncFoldersCompanion
    extends UpdateCompanion<DismissedSyncFolderRow> {
  final Value<String> platform;
  final Value<String> folderId;
  final Value<int> rowid;
  const DismissedSyncFoldersCompanion({
    this.platform = const Value.absent(),
    this.folderId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DismissedSyncFoldersCompanion.insert({
    required String platform,
    required String folderId,
    this.rowid = const Value.absent(),
  }) : platform = Value(platform),
       folderId = Value(folderId);
  static Insertable<DismissedSyncFolderRow> custom({
    Expression<String>? platform,
    Expression<String>? folderId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (platform != null) 'platform': platform,
      if (folderId != null) 'folder_id': folderId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DismissedSyncFoldersCompanion copyWith({
    Value<String>? platform,
    Value<String>? folderId,
    Value<int>? rowid,
  }) {
    return DismissedSyncFoldersCompanion(
      platform: platform ?? this.platform,
      folderId: folderId ?? this.folderId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (platform.present) {
      map['platform'] = Variable<String>(platform.value);
    }
    if (folderId.present) {
      map['folder_id'] = Variable<String>(folderId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DismissedSyncFoldersCompanion(')
          ..write('platform: $platform, ')
          ..write('folderId: $folderId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $ItemsTable items = $ItemsTable(this);
  late final $SyncUnitsTable syncUnits = $SyncUnitsTable(this);
  late final $TrashItemsTable trashItems = $TrashItemsTable(this);
  late final $TagsTable tags = $TagsTable(this);
  late final $SettingsTable settings = $SettingsTable(this);
  late final $PlatformValueSnapshotsTable platformValueSnapshots =
      $PlatformValueSnapshotsTable(this);
  late final $ImportBatchesTable importBatches = $ImportBatchesTable(this);
  late final $CollectionsTable collections = $CollectionsTable(this);
  late final $CollectionItemsTable collectionItems = $CollectionItemsTable(
    this,
  );
  late final $ItemContentsTable itemContents = $ItemContentsTable(this);
  late final $DismissedSyncFoldersTable dismissedSyncFolders =
      $DismissedSyncFoldersTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    items,
    syncUnits,
    trashItems,
    tags,
    settings,
    platformValueSnapshots,
    importBatches,
    collections,
    collectionItems,
    itemContents,
    dismissedSyncFolders,
  ];
}

typedef $$ItemsTableCreateCompanionBuilder =
    ItemsCompanion Function({
      required String id,
      required String contentKey,
      required String sourceType,
      required String platform,
      required String nativeId,
      required String title,
      Value<String?> summary,
      required String url,
      required String jumpUrl,
      Value<String?> coverUrl,
      Value<String?> authorName,
      Value<String?> authorUrl,
      Value<String?> collectedAt,
      required String timeConfidence,
      Value<String?> sourceFolderId,
      Value<String?> sourceFolderName,
      Value<String> tags,
      Value<String?> note,
      Value<String> status,
      Value<String> favoriteState,
      Value<String> likeState,
      required String importedAt,
      required String lastSeenAt,
      required String importBatchId,
      Value<String?> extra,
      Value<int> rowid,
    });
typedef $$ItemsTableUpdateCompanionBuilder =
    ItemsCompanion Function({
      Value<String> id,
      Value<String> contentKey,
      Value<String> sourceType,
      Value<String> platform,
      Value<String> nativeId,
      Value<String> title,
      Value<String?> summary,
      Value<String> url,
      Value<String> jumpUrl,
      Value<String?> coverUrl,
      Value<String?> authorName,
      Value<String?> authorUrl,
      Value<String?> collectedAt,
      Value<String> timeConfidence,
      Value<String?> sourceFolderId,
      Value<String?> sourceFolderName,
      Value<String> tags,
      Value<String?> note,
      Value<String> status,
      Value<String> favoriteState,
      Value<String> likeState,
      Value<String> importedAt,
      Value<String> lastSeenAt,
      Value<String> importBatchId,
      Value<String?> extra,
      Value<int> rowid,
    });

class $$ItemsTableFilterComposer extends Composer<_$AppDatabase, $ItemsTable> {
  $$ItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentKey => $composableBuilder(
    column: $table.contentKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceType => $composableBuilder(
    column: $table.sourceType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get platform => $composableBuilder(
    column: $table.platform,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nativeId => $composableBuilder(
    column: $table.nativeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get summary => $composableBuilder(
    column: $table.summary,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get jumpUrl => $composableBuilder(
    column: $table.jumpUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get authorName => $composableBuilder(
    column: $table.authorName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get authorUrl => $composableBuilder(
    column: $table.authorUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get collectedAt => $composableBuilder(
    column: $table.collectedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get timeConfidence => $composableBuilder(
    column: $table.timeConfidence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceFolderId => $composableBuilder(
    column: $table.sourceFolderId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceFolderName => $composableBuilder(
    column: $table.sourceFolderName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tags => $composableBuilder(
    column: $table.tags,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get favoriteState => $composableBuilder(
    column: $table.favoriteState,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get likeState => $composableBuilder(
    column: $table.likeState,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastSeenAt => $composableBuilder(
    column: $table.lastSeenAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get importBatchId => $composableBuilder(
    column: $table.importBatchId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get extra => $composableBuilder(
    column: $table.extra,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ItemsTableOrderingComposer
    extends Composer<_$AppDatabase, $ItemsTable> {
  $$ItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentKey => $composableBuilder(
    column: $table.contentKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceType => $composableBuilder(
    column: $table.sourceType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get platform => $composableBuilder(
    column: $table.platform,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nativeId => $composableBuilder(
    column: $table.nativeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get summary => $composableBuilder(
    column: $table.summary,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get jumpUrl => $composableBuilder(
    column: $table.jumpUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get authorName => $composableBuilder(
    column: $table.authorName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get authorUrl => $composableBuilder(
    column: $table.authorUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get collectedAt => $composableBuilder(
    column: $table.collectedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get timeConfidence => $composableBuilder(
    column: $table.timeConfidence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceFolderId => $composableBuilder(
    column: $table.sourceFolderId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceFolderName => $composableBuilder(
    column: $table.sourceFolderName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tags => $composableBuilder(
    column: $table.tags,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get favoriteState => $composableBuilder(
    column: $table.favoriteState,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get likeState => $composableBuilder(
    column: $table.likeState,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastSeenAt => $composableBuilder(
    column: $table.lastSeenAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get importBatchId => $composableBuilder(
    column: $table.importBatchId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get extra => $composableBuilder(
    column: $table.extra,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ItemsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ItemsTable> {
  $$ItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get contentKey => $composableBuilder(
    column: $table.contentKey,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceType => $composableBuilder(
    column: $table.sourceType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get platform =>
      $composableBuilder(column: $table.platform, builder: (column) => column);

  GeneratedColumn<String> get nativeId =>
      $composableBuilder(column: $table.nativeId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get summary =>
      $composableBuilder(column: $table.summary, builder: (column) => column);

  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<String> get jumpUrl =>
      $composableBuilder(column: $table.jumpUrl, builder: (column) => column);

  GeneratedColumn<String> get coverUrl =>
      $composableBuilder(column: $table.coverUrl, builder: (column) => column);

  GeneratedColumn<String> get authorName => $composableBuilder(
    column: $table.authorName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get authorUrl =>
      $composableBuilder(column: $table.authorUrl, builder: (column) => column);

  GeneratedColumn<String> get collectedAt => $composableBuilder(
    column: $table.collectedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get timeConfidence => $composableBuilder(
    column: $table.timeConfidence,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceFolderId => $composableBuilder(
    column: $table.sourceFolderId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceFolderName => $composableBuilder(
    column: $table.sourceFolderName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get tags =>
      $composableBuilder(column: $table.tags, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get favoriteState => $composableBuilder(
    column: $table.favoriteState,
    builder: (column) => column,
  );

  GeneratedColumn<String> get likeState =>
      $composableBuilder(column: $table.likeState, builder: (column) => column);

  GeneratedColumn<String> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastSeenAt => $composableBuilder(
    column: $table.lastSeenAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get importBatchId => $composableBuilder(
    column: $table.importBatchId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get extra =>
      $composableBuilder(column: $table.extra, builder: (column) => column);
}

class $$ItemsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ItemsTable,
          ItemRow,
          $$ItemsTableFilterComposer,
          $$ItemsTableOrderingComposer,
          $$ItemsTableAnnotationComposer,
          $$ItemsTableCreateCompanionBuilder,
          $$ItemsTableUpdateCompanionBuilder,
          (ItemRow, BaseReferences<_$AppDatabase, $ItemsTable, ItemRow>),
          ItemRow,
          PrefetchHooks Function()
        > {
  $$ItemsTableTableManager(_$AppDatabase db, $ItemsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> contentKey = const Value.absent(),
                Value<String> sourceType = const Value.absent(),
                Value<String> platform = const Value.absent(),
                Value<String> nativeId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String?> summary = const Value.absent(),
                Value<String> url = const Value.absent(),
                Value<String> jumpUrl = const Value.absent(),
                Value<String?> coverUrl = const Value.absent(),
                Value<String?> authorName = const Value.absent(),
                Value<String?> authorUrl = const Value.absent(),
                Value<String?> collectedAt = const Value.absent(),
                Value<String> timeConfidence = const Value.absent(),
                Value<String?> sourceFolderId = const Value.absent(),
                Value<String?> sourceFolderName = const Value.absent(),
                Value<String> tags = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> favoriteState = const Value.absent(),
                Value<String> likeState = const Value.absent(),
                Value<String> importedAt = const Value.absent(),
                Value<String> lastSeenAt = const Value.absent(),
                Value<String> importBatchId = const Value.absent(),
                Value<String?> extra = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ItemsCompanion(
                id: id,
                contentKey: contentKey,
                sourceType: sourceType,
                platform: platform,
                nativeId: nativeId,
                title: title,
                summary: summary,
                url: url,
                jumpUrl: jumpUrl,
                coverUrl: coverUrl,
                authorName: authorName,
                authorUrl: authorUrl,
                collectedAt: collectedAt,
                timeConfidence: timeConfidence,
                sourceFolderId: sourceFolderId,
                sourceFolderName: sourceFolderName,
                tags: tags,
                note: note,
                status: status,
                favoriteState: favoriteState,
                likeState: likeState,
                importedAt: importedAt,
                lastSeenAt: lastSeenAt,
                importBatchId: importBatchId,
                extra: extra,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String contentKey,
                required String sourceType,
                required String platform,
                required String nativeId,
                required String title,
                Value<String?> summary = const Value.absent(),
                required String url,
                required String jumpUrl,
                Value<String?> coverUrl = const Value.absent(),
                Value<String?> authorName = const Value.absent(),
                Value<String?> authorUrl = const Value.absent(),
                Value<String?> collectedAt = const Value.absent(),
                required String timeConfidence,
                Value<String?> sourceFolderId = const Value.absent(),
                Value<String?> sourceFolderName = const Value.absent(),
                Value<String> tags = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> favoriteState = const Value.absent(),
                Value<String> likeState = const Value.absent(),
                required String importedAt,
                required String lastSeenAt,
                required String importBatchId,
                Value<String?> extra = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ItemsCompanion.insert(
                id: id,
                contentKey: contentKey,
                sourceType: sourceType,
                platform: platform,
                nativeId: nativeId,
                title: title,
                summary: summary,
                url: url,
                jumpUrl: jumpUrl,
                coverUrl: coverUrl,
                authorName: authorName,
                authorUrl: authorUrl,
                collectedAt: collectedAt,
                timeConfidence: timeConfidence,
                sourceFolderId: sourceFolderId,
                sourceFolderName: sourceFolderName,
                tags: tags,
                note: note,
                status: status,
                favoriteState: favoriteState,
                likeState: likeState,
                importedAt: importedAt,
                lastSeenAt: lastSeenAt,
                importBatchId: importBatchId,
                extra: extra,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ItemsTable, ItemRow>(table),
                  BaseReferences<_$AppDatabase, $ItemsTable, ItemRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ItemsTable,
      ItemRow,
      $$ItemsTableFilterComposer,
      $$ItemsTableOrderingComposer,
      $$ItemsTableAnnotationComposer,
      $$ItemsTableCreateCompanionBuilder,
      $$ItemsTableUpdateCompanionBuilder,
      (ItemRow, BaseReferences<_$AppDatabase, $ItemsTable, ItemRow>),
      ItemRow,
      PrefetchHooks Function()
    >;
typedef $$SyncUnitsTableCreateCompanionBuilder =
    SyncUnitsCompanion Function({
      required String id,
      required String platform,
      required String folderId,
      required String folderName,
      required String name,
      Value<int> itemCount,
      Value<String> status,
      required String createdAt,
      Value<int> rowid,
    });
typedef $$SyncUnitsTableUpdateCompanionBuilder =
    SyncUnitsCompanion Function({
      Value<String> id,
      Value<String> platform,
      Value<String> folderId,
      Value<String> folderName,
      Value<String> name,
      Value<int> itemCount,
      Value<String> status,
      Value<String> createdAt,
      Value<int> rowid,
    });

class $$SyncUnitsTableFilterComposer
    extends Composer<_$AppDatabase, $SyncUnitsTable> {
  $$SyncUnitsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get platform => $composableBuilder(
    column: $table.platform,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get folderId => $composableBuilder(
    column: $table.folderId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get folderName => $composableBuilder(
    column: $table.folderName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get itemCount => $composableBuilder(
    column: $table.itemCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncUnitsTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncUnitsTable> {
  $$SyncUnitsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get platform => $composableBuilder(
    column: $table.platform,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get folderId => $composableBuilder(
    column: $table.folderId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get folderName => $composableBuilder(
    column: $table.folderName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get itemCount => $composableBuilder(
    column: $table.itemCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncUnitsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncUnitsTable> {
  $$SyncUnitsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get platform =>
      $composableBuilder(column: $table.platform, builder: (column) => column);

  GeneratedColumn<String> get folderId =>
      $composableBuilder(column: $table.folderId, builder: (column) => column);

  GeneratedColumn<String> get folderName => $composableBuilder(
    column: $table.folderName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get itemCount =>
      $composableBuilder(column: $table.itemCount, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$SyncUnitsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncUnitsTable,
          SyncUnitRow,
          $$SyncUnitsTableFilterComposer,
          $$SyncUnitsTableOrderingComposer,
          $$SyncUnitsTableAnnotationComposer,
          $$SyncUnitsTableCreateCompanionBuilder,
          $$SyncUnitsTableUpdateCompanionBuilder,
          (
            SyncUnitRow,
            BaseReferences<_$AppDatabase, $SyncUnitsTable, SyncUnitRow>,
          ),
          SyncUnitRow,
          PrefetchHooks Function()
        > {
  $$SyncUnitsTableTableManager(_$AppDatabase db, $SyncUnitsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncUnitsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncUnitsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncUnitsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> platform = const Value.absent(),
                Value<String> folderId = const Value.absent(),
                Value<String> folderName = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> itemCount = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncUnitsCompanion(
                id: id,
                platform: platform,
                folderId: folderId,
                folderName: folderName,
                name: name,
                itemCount: itemCount,
                status: status,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String platform,
                required String folderId,
                required String folderName,
                required String name,
                Value<int> itemCount = const Value.absent(),
                Value<String> status = const Value.absent(),
                required String createdAt,
                Value<int> rowid = const Value.absent(),
              }) => SyncUnitsCompanion.insert(
                id: id,
                platform: platform,
                folderId: folderId,
                folderName: folderName,
                name: name,
                itemCount: itemCount,
                status: status,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncUnitsTable, SyncUnitRow>(table),
                  BaseReferences<_$AppDatabase, $SyncUnitsTable, SyncUnitRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncUnitsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncUnitsTable,
      SyncUnitRow,
      $$SyncUnitsTableFilterComposer,
      $$SyncUnitsTableOrderingComposer,
      $$SyncUnitsTableAnnotationComposer,
      $$SyncUnitsTableCreateCompanionBuilder,
      $$SyncUnitsTableUpdateCompanionBuilder,
      (
        SyncUnitRow,
        BaseReferences<_$AppDatabase, $SyncUnitsTable, SyncUnitRow>,
      ),
      SyncUnitRow,
      PrefetchHooks Function()
    >;
typedef $$TrashItemsTableCreateCompanionBuilder =
    TrashItemsCompanion Function({
      required String id,
      required String title,
      required String platform,
      Value<String> tags,
      Value<String?> note,
      Value<String?> collectionName,
      Value<int> collectionAvailable,
      required String deletedAt,
      required String expiresAt,
      Value<int> rowid,
    });
typedef $$TrashItemsTableUpdateCompanionBuilder =
    TrashItemsCompanion Function({
      Value<String> id,
      Value<String> title,
      Value<String> platform,
      Value<String> tags,
      Value<String?> note,
      Value<String?> collectionName,
      Value<int> collectionAvailable,
      Value<String> deletedAt,
      Value<String> expiresAt,
      Value<int> rowid,
    });

class $$TrashItemsTableFilterComposer
    extends Composer<_$AppDatabase, $TrashItemsTable> {
  $$TrashItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get platform => $composableBuilder(
    column: $table.platform,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tags => $composableBuilder(
    column: $table.tags,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get collectionName => $composableBuilder(
    column: $table.collectionName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get collectionAvailable => $composableBuilder(
    column: $table.collectionAvailable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TrashItemsTableOrderingComposer
    extends Composer<_$AppDatabase, $TrashItemsTable> {
  $$TrashItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get platform => $composableBuilder(
    column: $table.platform,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tags => $composableBuilder(
    column: $table.tags,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get collectionName => $composableBuilder(
    column: $table.collectionName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get collectionAvailable => $composableBuilder(
    column: $table.collectionAvailable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TrashItemsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TrashItemsTable> {
  $$TrashItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get platform =>
      $composableBuilder(column: $table.platform, builder: (column) => column);

  GeneratedColumn<String> get tags =>
      $composableBuilder(column: $table.tags, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<String> get collectionName => $composableBuilder(
    column: $table.collectionName,
    builder: (column) => column,
  );

  GeneratedColumn<int> get collectionAvailable => $composableBuilder(
    column: $table.collectionAvailable,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<String> get expiresAt =>
      $composableBuilder(column: $table.expiresAt, builder: (column) => column);
}

class $$TrashItemsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TrashItemsTable,
          TrashItemRow,
          $$TrashItemsTableFilterComposer,
          $$TrashItemsTableOrderingComposer,
          $$TrashItemsTableAnnotationComposer,
          $$TrashItemsTableCreateCompanionBuilder,
          $$TrashItemsTableUpdateCompanionBuilder,
          (
            TrashItemRow,
            BaseReferences<_$AppDatabase, $TrashItemsTable, TrashItemRow>,
          ),
          TrashItemRow,
          PrefetchHooks Function()
        > {
  $$TrashItemsTableTableManager(_$AppDatabase db, $TrashItemsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TrashItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TrashItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TrashItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> platform = const Value.absent(),
                Value<String> tags = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<String?> collectionName = const Value.absent(),
                Value<int> collectionAvailable = const Value.absent(),
                Value<String> deletedAt = const Value.absent(),
                Value<String> expiresAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TrashItemsCompanion(
                id: id,
                title: title,
                platform: platform,
                tags: tags,
                note: note,
                collectionName: collectionName,
                collectionAvailable: collectionAvailable,
                deletedAt: deletedAt,
                expiresAt: expiresAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String title,
                required String platform,
                Value<String> tags = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<String?> collectionName = const Value.absent(),
                Value<int> collectionAvailable = const Value.absent(),
                required String deletedAt,
                required String expiresAt,
                Value<int> rowid = const Value.absent(),
              }) => TrashItemsCompanion.insert(
                id: id,
                title: title,
                platform: platform,
                tags: tags,
                note: note,
                collectionName: collectionName,
                collectionAvailable: collectionAvailable,
                deletedAt: deletedAt,
                expiresAt: expiresAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TrashItemsTable, TrashItemRow>(table),
                  BaseReferences<_$AppDatabase, $TrashItemsTable, TrashItemRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TrashItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TrashItemsTable,
      TrashItemRow,
      $$TrashItemsTableFilterComposer,
      $$TrashItemsTableOrderingComposer,
      $$TrashItemsTableAnnotationComposer,
      $$TrashItemsTableCreateCompanionBuilder,
      $$TrashItemsTableUpdateCompanionBuilder,
      (
        TrashItemRow,
        BaseReferences<_$AppDatabase, $TrashItemsTable, TrashItemRow>,
      ),
      TrashItemRow,
      PrefetchHooks Function()
    >;
typedef $$TagsTableCreateCompanionBuilder =
    TagsCompanion Function({
      Value<int> id,
      required String name,
      Value<int> color,
    });
typedef $$TagsTableUpdateCompanionBuilder =
    TagsCompanion Function({
      Value<int> id,
      Value<String> name,
      Value<int> color,
    });

class $$TagsTableFilterComposer extends Composer<_$AppDatabase, $TagsTable> {
  $$TagsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TagsTableOrderingComposer extends Composer<_$AppDatabase, $TagsTable> {
  $$TagsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TagsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TagsTable> {
  $$TagsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);
}

class $$TagsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TagsTable,
          TagRow,
          $$TagsTableFilterComposer,
          $$TagsTableOrderingComposer,
          $$TagsTableAnnotationComposer,
          $$TagsTableCreateCompanionBuilder,
          $$TagsTableUpdateCompanionBuilder,
          (TagRow, BaseReferences<_$AppDatabase, $TagsTable, TagRow>),
          TagRow,
          PrefetchHooks Function()
        > {
  $$TagsTableTableManager(_$AppDatabase db, $TagsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TagsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TagsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TagsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> color = const Value.absent(),
              }) => TagsCompanion(id: id, name: name, color: color),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                Value<int> color = const Value.absent(),
              }) => TagsCompanion.insert(id: id, name: name, color: color),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TagsTable, TagRow>(table),
                  BaseReferences<_$AppDatabase, $TagsTable, TagRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TagsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TagsTable,
      TagRow,
      $$TagsTableFilterComposer,
      $$TagsTableOrderingComposer,
      $$TagsTableAnnotationComposer,
      $$TagsTableCreateCompanionBuilder,
      $$TagsTableUpdateCompanionBuilder,
      (TagRow, BaseReferences<_$AppDatabase, $TagsTable, TagRow>),
      TagRow,
      PrefetchHooks Function()
    >;
typedef $$SettingsTableCreateCompanionBuilder =
    SettingsCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$SettingsTableUpdateCompanionBuilder =
    SettingsCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$SettingsTableFilterComposer
    extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$SettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SettingsTable,
          SettingRow,
          $$SettingsTableFilterComposer,
          $$SettingsTableOrderingComposer,
          $$SettingsTableAnnotationComposer,
          $$SettingsTableCreateCompanionBuilder,
          $$SettingsTableUpdateCompanionBuilder,
          (
            SettingRow,
            BaseReferences<_$AppDatabase, $SettingsTable, SettingRow>,
          ),
          SettingRow,
          PrefetchHooks Function()
        > {
  $$SettingsTableTableManager(_$AppDatabase db, $SettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SettingsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => SettingsCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SettingsTable, SettingRow>(table),
                  BaseReferences<_$AppDatabase, $SettingsTable, SettingRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SettingsTable,
      SettingRow,
      $$SettingsTableFilterComposer,
      $$SettingsTableOrderingComposer,
      $$SettingsTableAnnotationComposer,
      $$SettingsTableCreateCompanionBuilder,
      $$SettingsTableUpdateCompanionBuilder,
      (SettingRow, BaseReferences<_$AppDatabase, $SettingsTable, SettingRow>),
      SettingRow,
      PrefetchHooks Function()
    >;
typedef $$PlatformValueSnapshotsTableCreateCompanionBuilder =
    PlatformValueSnapshotsCompanion Function({
      required String itemId,
      required String field,
      Value<String?> value,
      required String updatedAt,
      Value<int> rowid,
    });
typedef $$PlatformValueSnapshotsTableUpdateCompanionBuilder =
    PlatformValueSnapshotsCompanion Function({
      Value<String> itemId,
      Value<String> field,
      Value<String?> value,
      Value<String> updatedAt,
      Value<int> rowid,
    });

class $$PlatformValueSnapshotsTableFilterComposer
    extends Composer<_$AppDatabase, $PlatformValueSnapshotsTable> {
  $$PlatformValueSnapshotsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get field => $composableBuilder(
    column: $table.field,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PlatformValueSnapshotsTableOrderingComposer
    extends Composer<_$AppDatabase, $PlatformValueSnapshotsTable> {
  $$PlatformValueSnapshotsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get field => $composableBuilder(
    column: $table.field,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PlatformValueSnapshotsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PlatformValueSnapshotsTable> {
  $$PlatformValueSnapshotsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get itemId =>
      $composableBuilder(column: $table.itemId, builder: (column) => column);

  GeneratedColumn<String> get field =>
      $composableBuilder(column: $table.field, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$PlatformValueSnapshotsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PlatformValueSnapshotsTable,
          PlatformValueSnapshotRow,
          $$PlatformValueSnapshotsTableFilterComposer,
          $$PlatformValueSnapshotsTableOrderingComposer,
          $$PlatformValueSnapshotsTableAnnotationComposer,
          $$PlatformValueSnapshotsTableCreateCompanionBuilder,
          $$PlatformValueSnapshotsTableUpdateCompanionBuilder,
          (
            PlatformValueSnapshotRow,
            BaseReferences<
              _$AppDatabase,
              $PlatformValueSnapshotsTable,
              PlatformValueSnapshotRow
            >,
          ),
          PlatformValueSnapshotRow,
          PrefetchHooks Function()
        > {
  $$PlatformValueSnapshotsTableTableManager(
    _$AppDatabase db,
    $PlatformValueSnapshotsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlatformValueSnapshotsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$PlatformValueSnapshotsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$PlatformValueSnapshotsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> itemId = const Value.absent(),
                Value<String> field = const Value.absent(),
                Value<String?> value = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlatformValueSnapshotsCompanion(
                itemId: itemId,
                field: field,
                value: value,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String itemId,
                required String field,
                Value<String?> value = const Value.absent(),
                required String updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => PlatformValueSnapshotsCompanion.insert(
                itemId: itemId,
                field: field,
                value: value,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $PlatformValueSnapshotsTable,
                    PlatformValueSnapshotRow
                  >(table),
                  BaseReferences<
                    _$AppDatabase,
                    $PlatformValueSnapshotsTable,
                    PlatformValueSnapshotRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PlatformValueSnapshotsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PlatformValueSnapshotsTable,
      PlatformValueSnapshotRow,
      $$PlatformValueSnapshotsTableFilterComposer,
      $$PlatformValueSnapshotsTableOrderingComposer,
      $$PlatformValueSnapshotsTableAnnotationComposer,
      $$PlatformValueSnapshotsTableCreateCompanionBuilder,
      $$PlatformValueSnapshotsTableUpdateCompanionBuilder,
      (
        PlatformValueSnapshotRow,
        BaseReferences<
          _$AppDatabase,
          $PlatformValueSnapshotsTable,
          PlatformValueSnapshotRow
        >,
      ),
      PlatformValueSnapshotRow,
      PrefetchHooks Function()
    >;
typedef $$ImportBatchesTableCreateCompanionBuilder =
    ImportBatchesCompanion Function({
      required String id,
      required String kind,
      required String accountId,
      required String startedAt,
      required String finishedAt,
      required String status,
      Value<int> fetched,
      Value<int> added,
      Value<int> updated,
      Value<int> skipped,
      Value<int> failed,
      Value<int> truncated,
      Value<String?> errorCode,
      Value<String?> errorMessage,
      Value<int> skippedIncomplete,
      Value<int> skippedDuplicate,
      Value<int> rowid,
    });
typedef $$ImportBatchesTableUpdateCompanionBuilder =
    ImportBatchesCompanion Function({
      Value<String> id,
      Value<String> kind,
      Value<String> accountId,
      Value<String> startedAt,
      Value<String> finishedAt,
      Value<String> status,
      Value<int> fetched,
      Value<int> added,
      Value<int> updated,
      Value<int> skipped,
      Value<int> failed,
      Value<int> truncated,
      Value<String?> errorCode,
      Value<String?> errorMessage,
      Value<int> skippedIncomplete,
      Value<int> skippedDuplicate,
      Value<int> rowid,
    });

class $$ImportBatchesTableFilterComposer
    extends Composer<_$AppDatabase, $ImportBatchesTable> {
  $$ImportBatchesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get accountId => $composableBuilder(
    column: $table.accountId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fetched => $composableBuilder(
    column: $table.fetched,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get added => $composableBuilder(
    column: $table.added,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updated => $composableBuilder(
    column: $table.updated,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get skipped => $composableBuilder(
    column: $table.skipped,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get failed => $composableBuilder(
    column: $table.failed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get truncated => $composableBuilder(
    column: $table.truncated,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get errorCode => $composableBuilder(
    column: $table.errorCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get skippedIncomplete => $composableBuilder(
    column: $table.skippedIncomplete,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get skippedDuplicate => $composableBuilder(
    column: $table.skippedDuplicate,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ImportBatchesTableOrderingComposer
    extends Composer<_$AppDatabase, $ImportBatchesTable> {
  $$ImportBatchesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get accountId => $composableBuilder(
    column: $table.accountId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fetched => $composableBuilder(
    column: $table.fetched,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get added => $composableBuilder(
    column: $table.added,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updated => $composableBuilder(
    column: $table.updated,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get skipped => $composableBuilder(
    column: $table.skipped,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get failed => $composableBuilder(
    column: $table.failed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get truncated => $composableBuilder(
    column: $table.truncated,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get errorCode => $composableBuilder(
    column: $table.errorCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get skippedIncomplete => $composableBuilder(
    column: $table.skippedIncomplete,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get skippedDuplicate => $composableBuilder(
    column: $table.skippedDuplicate,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ImportBatchesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ImportBatchesTable> {
  $$ImportBatchesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get accountId =>
      $composableBuilder(column: $table.accountId, builder: (column) => column);

  GeneratedColumn<String> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<String> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get fetched =>
      $composableBuilder(column: $table.fetched, builder: (column) => column);

  GeneratedColumn<int> get added =>
      $composableBuilder(column: $table.added, builder: (column) => column);

  GeneratedColumn<int> get updated =>
      $composableBuilder(column: $table.updated, builder: (column) => column);

  GeneratedColumn<int> get skipped =>
      $composableBuilder(column: $table.skipped, builder: (column) => column);

  GeneratedColumn<int> get failed =>
      $composableBuilder(column: $table.failed, builder: (column) => column);

  GeneratedColumn<int> get truncated =>
      $composableBuilder(column: $table.truncated, builder: (column) => column);

  GeneratedColumn<String> get errorCode =>
      $composableBuilder(column: $table.errorCode, builder: (column) => column);

  GeneratedColumn<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => column,
  );

  GeneratedColumn<int> get skippedIncomplete => $composableBuilder(
    column: $table.skippedIncomplete,
    builder: (column) => column,
  );

  GeneratedColumn<int> get skippedDuplicate => $composableBuilder(
    column: $table.skippedDuplicate,
    builder: (column) => column,
  );
}

class $$ImportBatchesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ImportBatchesTable,
          ImportBatchRow,
          $$ImportBatchesTableFilterComposer,
          $$ImportBatchesTableOrderingComposer,
          $$ImportBatchesTableAnnotationComposer,
          $$ImportBatchesTableCreateCompanionBuilder,
          $$ImportBatchesTableUpdateCompanionBuilder,
          (
            ImportBatchRow,
            BaseReferences<_$AppDatabase, $ImportBatchesTable, ImportBatchRow>,
          ),
          ImportBatchRow,
          PrefetchHooks Function()
        > {
  $$ImportBatchesTableTableManager(_$AppDatabase db, $ImportBatchesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ImportBatchesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ImportBatchesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ImportBatchesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> accountId = const Value.absent(),
                Value<String> startedAt = const Value.absent(),
                Value<String> finishedAt = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> fetched = const Value.absent(),
                Value<int> added = const Value.absent(),
                Value<int> updated = const Value.absent(),
                Value<int> skipped = const Value.absent(),
                Value<int> failed = const Value.absent(),
                Value<int> truncated = const Value.absent(),
                Value<String?> errorCode = const Value.absent(),
                Value<String?> errorMessage = const Value.absent(),
                Value<int> skippedIncomplete = const Value.absent(),
                Value<int> skippedDuplicate = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ImportBatchesCompanion(
                id: id,
                kind: kind,
                accountId: accountId,
                startedAt: startedAt,
                finishedAt: finishedAt,
                status: status,
                fetched: fetched,
                added: added,
                updated: updated,
                skipped: skipped,
                failed: failed,
                truncated: truncated,
                errorCode: errorCode,
                errorMessage: errorMessage,
                skippedIncomplete: skippedIncomplete,
                skippedDuplicate: skippedDuplicate,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String kind,
                required String accountId,
                required String startedAt,
                required String finishedAt,
                required String status,
                Value<int> fetched = const Value.absent(),
                Value<int> added = const Value.absent(),
                Value<int> updated = const Value.absent(),
                Value<int> skipped = const Value.absent(),
                Value<int> failed = const Value.absent(),
                Value<int> truncated = const Value.absent(),
                Value<String?> errorCode = const Value.absent(),
                Value<String?> errorMessage = const Value.absent(),
                Value<int> skippedIncomplete = const Value.absent(),
                Value<int> skippedDuplicate = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ImportBatchesCompanion.insert(
                id: id,
                kind: kind,
                accountId: accountId,
                startedAt: startedAt,
                finishedAt: finishedAt,
                status: status,
                fetched: fetched,
                added: added,
                updated: updated,
                skipped: skipped,
                failed: failed,
                truncated: truncated,
                errorCode: errorCode,
                errorMessage: errorMessage,
                skippedIncomplete: skippedIncomplete,
                skippedDuplicate: skippedDuplicate,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ImportBatchesTable, ImportBatchRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ImportBatchesTable,
                    ImportBatchRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ImportBatchesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ImportBatchesTable,
      ImportBatchRow,
      $$ImportBatchesTableFilterComposer,
      $$ImportBatchesTableOrderingComposer,
      $$ImportBatchesTableAnnotationComposer,
      $$ImportBatchesTableCreateCompanionBuilder,
      $$ImportBatchesTableUpdateCompanionBuilder,
      (
        ImportBatchRow,
        BaseReferences<_$AppDatabase, $ImportBatchesTable, ImportBatchRow>,
      ),
      ImportBatchRow,
      PrefetchHooks Function()
    >;
typedef $$CollectionsTableCreateCompanionBuilder =
    CollectionsCompanion Function({
      required String id,
      required String name,
      Value<String?> description,
      Value<int> sortOrder,
      Value<int> rowid,
    });
typedef $$CollectionsTableUpdateCompanionBuilder =
    CollectionsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String?> description,
      Value<int> sortOrder,
      Value<int> rowid,
    });

class $$CollectionsTableFilterComposer
    extends Composer<_$AppDatabase, $CollectionsTable> {
  $$CollectionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CollectionsTableOrderingComposer
    extends Composer<_$AppDatabase, $CollectionsTable> {
  $$CollectionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CollectionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CollectionsTable> {
  $$CollectionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);
}

class $$CollectionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CollectionsTable,
          CollectionRow,
          $$CollectionsTableFilterComposer,
          $$CollectionsTableOrderingComposer,
          $$CollectionsTableAnnotationComposer,
          $$CollectionsTableCreateCompanionBuilder,
          $$CollectionsTableUpdateCompanionBuilder,
          (
            CollectionRow,
            BaseReferences<_$AppDatabase, $CollectionsTable, CollectionRow>,
          ),
          CollectionRow,
          PrefetchHooks Function()
        > {
  $$CollectionsTableTableManager(_$AppDatabase db, $CollectionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CollectionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CollectionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CollectionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CollectionsCompanion(
                id: id,
                name: name,
                description: description,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String?> description = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CollectionsCompanion.insert(
                id: id,
                name: name,
                description: description,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CollectionsTable, CollectionRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $CollectionsTable,
                    CollectionRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CollectionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CollectionsTable,
      CollectionRow,
      $$CollectionsTableFilterComposer,
      $$CollectionsTableOrderingComposer,
      $$CollectionsTableAnnotationComposer,
      $$CollectionsTableCreateCompanionBuilder,
      $$CollectionsTableUpdateCompanionBuilder,
      (
        CollectionRow,
        BaseReferences<_$AppDatabase, $CollectionsTable, CollectionRow>,
      ),
      CollectionRow,
      PrefetchHooks Function()
    >;
typedef $$CollectionItemsTableCreateCompanionBuilder =
    CollectionItemsCompanion Function({
      required String collectionId,
      required String itemId,
      Value<int> rowid,
    });
typedef $$CollectionItemsTableUpdateCompanionBuilder =
    CollectionItemsCompanion Function({
      Value<String> collectionId,
      Value<String> itemId,
      Value<int> rowid,
    });

class $$CollectionItemsTableFilterComposer
    extends Composer<_$AppDatabase, $CollectionItemsTable> {
  $$CollectionItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get collectionId => $composableBuilder(
    column: $table.collectionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CollectionItemsTableOrderingComposer
    extends Composer<_$AppDatabase, $CollectionItemsTable> {
  $$CollectionItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get collectionId => $composableBuilder(
    column: $table.collectionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CollectionItemsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CollectionItemsTable> {
  $$CollectionItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get collectionId => $composableBuilder(
    column: $table.collectionId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get itemId =>
      $composableBuilder(column: $table.itemId, builder: (column) => column);
}

class $$CollectionItemsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CollectionItemsTable,
          CollectionItemRow,
          $$CollectionItemsTableFilterComposer,
          $$CollectionItemsTableOrderingComposer,
          $$CollectionItemsTableAnnotationComposer,
          $$CollectionItemsTableCreateCompanionBuilder,
          $$CollectionItemsTableUpdateCompanionBuilder,
          (
            CollectionItemRow,
            BaseReferences<
              _$AppDatabase,
              $CollectionItemsTable,
              CollectionItemRow
            >,
          ),
          CollectionItemRow,
          PrefetchHooks Function()
        > {
  $$CollectionItemsTableTableManager(
    _$AppDatabase db,
    $CollectionItemsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CollectionItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CollectionItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CollectionItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> collectionId = const Value.absent(),
                Value<String> itemId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CollectionItemsCompanion(
                collectionId: collectionId,
                itemId: itemId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String collectionId,
                required String itemId,
                Value<int> rowid = const Value.absent(),
              }) => CollectionItemsCompanion.insert(
                collectionId: collectionId,
                itemId: itemId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CollectionItemsTable, CollectionItemRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $CollectionItemsTable,
                    CollectionItemRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CollectionItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CollectionItemsTable,
      CollectionItemRow,
      $$CollectionItemsTableFilterComposer,
      $$CollectionItemsTableOrderingComposer,
      $$CollectionItemsTableAnnotationComposer,
      $$CollectionItemsTableCreateCompanionBuilder,
      $$CollectionItemsTableUpdateCompanionBuilder,
      (
        CollectionItemRow,
        BaseReferences<_$AppDatabase, $CollectionItemsTable, CollectionItemRow>,
      ),
      CollectionItemRow,
      PrefetchHooks Function()
    >;
typedef $$ItemContentsTableCreateCompanionBuilder =
    ItemContentsCompanion Function({
      required String itemId,
      required String platform,
      required String contentType,
      Value<String?> title,
      required String payloadJson,
      required String fetchedAt,
      required String contentStatus,
      Value<int> rowid,
    });
typedef $$ItemContentsTableUpdateCompanionBuilder =
    ItemContentsCompanion Function({
      Value<String> itemId,
      Value<String> platform,
      Value<String> contentType,
      Value<String?> title,
      Value<String> payloadJson,
      Value<String> fetchedAt,
      Value<String> contentStatus,
      Value<int> rowid,
    });

class $$ItemContentsTableFilterComposer
    extends Composer<_$AppDatabase, $ItemContentsTable> {
  $$ItemContentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get platform => $composableBuilder(
    column: $table.platform,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentStatus => $composableBuilder(
    column: $table.contentStatus,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ItemContentsTableOrderingComposer
    extends Composer<_$AppDatabase, $ItemContentsTable> {
  $$ItemContentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get platform => $composableBuilder(
    column: $table.platform,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentStatus => $composableBuilder(
    column: $table.contentStatus,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ItemContentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ItemContentsTable> {
  $$ItemContentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get itemId =>
      $composableBuilder(column: $table.itemId, builder: (column) => column);

  GeneratedColumn<String> get platform =>
      $composableBuilder(column: $table.platform, builder: (column) => column);

  GeneratedColumn<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => column);

  GeneratedColumn<String> get contentStatus => $composableBuilder(
    column: $table.contentStatus,
    builder: (column) => column,
  );
}

class $$ItemContentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ItemContentsTable,
          ItemContentRow,
          $$ItemContentsTableFilterComposer,
          $$ItemContentsTableOrderingComposer,
          $$ItemContentsTableAnnotationComposer,
          $$ItemContentsTableCreateCompanionBuilder,
          $$ItemContentsTableUpdateCompanionBuilder,
          (
            ItemContentRow,
            BaseReferences<_$AppDatabase, $ItemContentsTable, ItemContentRow>,
          ),
          ItemContentRow,
          PrefetchHooks Function()
        > {
  $$ItemContentsTableTableManager(_$AppDatabase db, $ItemContentsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ItemContentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ItemContentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ItemContentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> itemId = const Value.absent(),
                Value<String> platform = const Value.absent(),
                Value<String> contentType = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<String> fetchedAt = const Value.absent(),
                Value<String> contentStatus = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ItemContentsCompanion(
                itemId: itemId,
                platform: platform,
                contentType: contentType,
                title: title,
                payloadJson: payloadJson,
                fetchedAt: fetchedAt,
                contentStatus: contentStatus,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String itemId,
                required String platform,
                required String contentType,
                Value<String?> title = const Value.absent(),
                required String payloadJson,
                required String fetchedAt,
                required String contentStatus,
                Value<int> rowid = const Value.absent(),
              }) => ItemContentsCompanion.insert(
                itemId: itemId,
                platform: platform,
                contentType: contentType,
                title: title,
                payloadJson: payloadJson,
                fetchedAt: fetchedAt,
                contentStatus: contentStatus,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ItemContentsTable, ItemContentRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ItemContentsTable,
                    ItemContentRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ItemContentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ItemContentsTable,
      ItemContentRow,
      $$ItemContentsTableFilterComposer,
      $$ItemContentsTableOrderingComposer,
      $$ItemContentsTableAnnotationComposer,
      $$ItemContentsTableCreateCompanionBuilder,
      $$ItemContentsTableUpdateCompanionBuilder,
      (
        ItemContentRow,
        BaseReferences<_$AppDatabase, $ItemContentsTable, ItemContentRow>,
      ),
      ItemContentRow,
      PrefetchHooks Function()
    >;
typedef $$DismissedSyncFoldersTableCreateCompanionBuilder =
    DismissedSyncFoldersCompanion Function({
      required String platform,
      required String folderId,
      Value<int> rowid,
    });
typedef $$DismissedSyncFoldersTableUpdateCompanionBuilder =
    DismissedSyncFoldersCompanion Function({
      Value<String> platform,
      Value<String> folderId,
      Value<int> rowid,
    });

class $$DismissedSyncFoldersTableFilterComposer
    extends Composer<_$AppDatabase, $DismissedSyncFoldersTable> {
  $$DismissedSyncFoldersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get platform => $composableBuilder(
    column: $table.platform,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get folderId => $composableBuilder(
    column: $table.folderId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DismissedSyncFoldersTableOrderingComposer
    extends Composer<_$AppDatabase, $DismissedSyncFoldersTable> {
  $$DismissedSyncFoldersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get platform => $composableBuilder(
    column: $table.platform,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get folderId => $composableBuilder(
    column: $table.folderId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DismissedSyncFoldersTableAnnotationComposer
    extends Composer<_$AppDatabase, $DismissedSyncFoldersTable> {
  $$DismissedSyncFoldersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get platform =>
      $composableBuilder(column: $table.platform, builder: (column) => column);

  GeneratedColumn<String> get folderId =>
      $composableBuilder(column: $table.folderId, builder: (column) => column);
}

class $$DismissedSyncFoldersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DismissedSyncFoldersTable,
          DismissedSyncFolderRow,
          $$DismissedSyncFoldersTableFilterComposer,
          $$DismissedSyncFoldersTableOrderingComposer,
          $$DismissedSyncFoldersTableAnnotationComposer,
          $$DismissedSyncFoldersTableCreateCompanionBuilder,
          $$DismissedSyncFoldersTableUpdateCompanionBuilder,
          (
            DismissedSyncFolderRow,
            BaseReferences<
              _$AppDatabase,
              $DismissedSyncFoldersTable,
              DismissedSyncFolderRow
            >,
          ),
          DismissedSyncFolderRow,
          PrefetchHooks Function()
        > {
  $$DismissedSyncFoldersTableTableManager(
    _$AppDatabase db,
    $DismissedSyncFoldersTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DismissedSyncFoldersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DismissedSyncFoldersTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$DismissedSyncFoldersTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> platform = const Value.absent(),
                Value<String> folderId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DismissedSyncFoldersCompanion(
                platform: platform,
                folderId: folderId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String platform,
                required String folderId,
                Value<int> rowid = const Value.absent(),
              }) => DismissedSyncFoldersCompanion.insert(
                platform: platform,
                folderId: folderId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $DismissedSyncFoldersTable,
                    DismissedSyncFolderRow
                  >(table),
                  BaseReferences<
                    _$AppDatabase,
                    $DismissedSyncFoldersTable,
                    DismissedSyncFolderRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DismissedSyncFoldersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DismissedSyncFoldersTable,
      DismissedSyncFolderRow,
      $$DismissedSyncFoldersTableFilterComposer,
      $$DismissedSyncFoldersTableOrderingComposer,
      $$DismissedSyncFoldersTableAnnotationComposer,
      $$DismissedSyncFoldersTableCreateCompanionBuilder,
      $$DismissedSyncFoldersTableUpdateCompanionBuilder,
      (
        DismissedSyncFolderRow,
        BaseReferences<
          _$AppDatabase,
          $DismissedSyncFoldersTable,
          DismissedSyncFolderRow
        >,
      ),
      DismissedSyncFolderRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$ItemsTableTableManager get items =>
      $$ItemsTableTableManager(_db, _db.items);
  $$SyncUnitsTableTableManager get syncUnits =>
      $$SyncUnitsTableTableManager(_db, _db.syncUnits);
  $$TrashItemsTableTableManager get trashItems =>
      $$TrashItemsTableTableManager(_db, _db.trashItems);
  $$TagsTableTableManager get tags => $$TagsTableTableManager(_db, _db.tags);
  $$SettingsTableTableManager get settings =>
      $$SettingsTableTableManager(_db, _db.settings);
  $$PlatformValueSnapshotsTableTableManager get platformValueSnapshots =>
      $$PlatformValueSnapshotsTableTableManager(
        _db,
        _db.platformValueSnapshots,
      );
  $$ImportBatchesTableTableManager get importBatches =>
      $$ImportBatchesTableTableManager(_db, _db.importBatches);
  $$CollectionsTableTableManager get collections =>
      $$CollectionsTableTableManager(_db, _db.collections);
  $$CollectionItemsTableTableManager get collectionItems =>
      $$CollectionItemsTableTableManager(_db, _db.collectionItems);
  $$ItemContentsTableTableManager get itemContents =>
      $$ItemContentsTableTableManager(_db, _db.itemContents);
  $$DismissedSyncFoldersTableTableManager get dismissedSyncFolders =>
      $$DismissedSyncFoldersTableTableManager(_db, _db.dismissedSyncFolders);
}
