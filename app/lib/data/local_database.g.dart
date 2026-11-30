// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'local_database.dart';

// ignore_for_file: type=lint
class $VaultMetaTableTable extends VaultMetaTable
    with TableInfo<$VaultMetaTableTable, VaultMetaTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $VaultMetaTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _vaultIdMeta = const VerificationMeta(
    'vaultId',
  );
  @override
  late final GeneratedColumn<String> vaultId = GeneratedColumn<String>(
    'vault_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currencyCodeMeta = const VerificationMeta(
    'currencyCode',
  );
  @override
  late final GeneratedColumn<String> currencyCode = GeneratedColumn<String>(
    'currency_code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('PKR'),
  );
  static const VerificationMeta _minorDigitsMeta = const VerificationMeta(
    'minorDigits',
  );
  @override
  late final GeneratedColumn<int> minorDigits = GeneratedColumn<int>(
    'minor_digits',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(2),
  );
  static const VerificationMeta _lastCursorMeta = const VerificationMeta(
    'lastCursor',
  );
  @override
  late final GeneratedColumn<BigInt> lastCursor = GeneratedColumn<BigInt>(
    'last_cursor',
    aliasedName,
    false,
    type: DriftSqlType.bigInt,
    requiredDuringInsert: false,
    defaultValue: Constant(BigInt.zero),
  );
  static const VerificationMeta _restoreEpochMeta = const VerificationMeta(
    'restoreEpoch',
  );
  @override
  late final GeneratedColumn<int> restoreEpoch = GeneratedColumn<int>(
    'restore_epoch',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _vaultStatusMeta = const VerificationMeta(
    'vaultStatus',
  );
  @override
  late final GeneratedColumn<String> vaultStatus = GeneratedColumn<String>(
    'vault_status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('active'),
  );
  static const VerificationMeta _hideAmountsMeta = const VerificationMeta(
    'hideAmounts',
  );
  @override
  late final GeneratedColumn<bool> hideAmounts = GeneratedColumn<bool>(
    'hide_amounts',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("hide_amounts" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _themePreferenceMeta = const VerificationMeta(
    'themePreference',
  );
  @override
  late final GeneratedColumn<String> themePreference = GeneratedColumn<String>(
    'theme_preference',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('system'),
  );
  static const VerificationMeta _soundsEnabledMeta = const VerificationMeta(
    'soundsEnabled',
  );
  @override
  late final GeneratedColumn<bool> soundsEnabled = GeneratedColumn<bool>(
    'sounds_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("sounds_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _hapticsEnabledMeta = const VerificationMeta(
    'hapticsEnabled',
  );
  @override
  late final GeneratedColumn<bool> hapticsEnabled = GeneratedColumn<bool>(
    'haptics_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("haptics_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _notificationDetailPreviewMeta =
      const VerificationMeta('notificationDetailPreview');
  @override
  late final GeneratedColumn<bool> notificationDetailPreview =
      GeneratedColumn<bool>(
        'notification_detail_preview',
        aliasedName,
        false,
        type: DriftSqlType.bool,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("notification_detail_preview" IN (0, 1))',
        ),
        defaultValue: const Constant(false),
      );
  @override
  List<GeneratedColumn> get $columns => [
    vaultId,
    ownerId,
    currencyCode,
    minorDigits,
    lastCursor,
    restoreEpoch,
    vaultStatus,
    hideAmounts,
    themePreference,
    soundsEnabled,
    hapticsEnabled,
    notificationDetailPreview,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'vault_meta_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<VaultMetaTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('vault_id')) {
      context.handle(
        _vaultIdMeta,
        vaultId.isAcceptableOrUnknown(data['vault_id']!, _vaultIdMeta),
      );
    } else if (isInserting) {
      context.missing(_vaultIdMeta);
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_ownerIdMeta);
    }
    if (data.containsKey('currency_code')) {
      context.handle(
        _currencyCodeMeta,
        currencyCode.isAcceptableOrUnknown(
          data['currency_code']!,
          _currencyCodeMeta,
        ),
      );
    }
    if (data.containsKey('minor_digits')) {
      context.handle(
        _minorDigitsMeta,
        minorDigits.isAcceptableOrUnknown(
          data['minor_digits']!,
          _minorDigitsMeta,
        ),
      );
    }
    if (data.containsKey('last_cursor')) {
      context.handle(
        _lastCursorMeta,
        lastCursor.isAcceptableOrUnknown(data['last_cursor']!, _lastCursorMeta),
      );
    }
    if (data.containsKey('restore_epoch')) {
      context.handle(
        _restoreEpochMeta,
        restoreEpoch.isAcceptableOrUnknown(
          data['restore_epoch']!,
          _restoreEpochMeta,
        ),
      );
    }
    if (data.containsKey('vault_status')) {
      context.handle(
        _vaultStatusMeta,
        vaultStatus.isAcceptableOrUnknown(
          data['vault_status']!,
          _vaultStatusMeta,
        ),
      );
    }
    if (data.containsKey('hide_amounts')) {
      context.handle(
        _hideAmountsMeta,
        hideAmounts.isAcceptableOrUnknown(
          data['hide_amounts']!,
          _hideAmountsMeta,
        ),
      );
    }
    if (data.containsKey('theme_preference')) {
      context.handle(
        _themePreferenceMeta,
        themePreference.isAcceptableOrUnknown(
          data['theme_preference']!,
          _themePreferenceMeta,
        ),
      );
    }
    if (data.containsKey('sounds_enabled')) {
      context.handle(
        _soundsEnabledMeta,
        soundsEnabled.isAcceptableOrUnknown(
          data['sounds_enabled']!,
          _soundsEnabledMeta,
        ),
      );
    }
    if (data.containsKey('haptics_enabled')) {
      context.handle(
        _hapticsEnabledMeta,
        hapticsEnabled.isAcceptableOrUnknown(
          data['haptics_enabled']!,
          _hapticsEnabledMeta,
        ),
      );
    }
    if (data.containsKey('notification_detail_preview')) {
      context.handle(
        _notificationDetailPreviewMeta,
        notificationDetailPreview.isAcceptableOrUnknown(
          data['notification_detail_preview']!,
          _notificationDetailPreviewMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {vaultId};
  @override
  VaultMetaTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return VaultMetaTableData(
      vaultId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}vault_id'],
      )!,
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      )!,
      currencyCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency_code'],
      )!,
      minorDigits: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}minor_digits'],
      )!,
      lastCursor: attachedDatabase.typeMapping.read(
        DriftSqlType.bigInt,
        data['${effectivePrefix}last_cursor'],
      )!,
      restoreEpoch: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}restore_epoch'],
      )!,
      vaultStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}vault_status'],
      )!,
      hideAmounts: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}hide_amounts'],
      )!,
      themePreference: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}theme_preference'],
      )!,
      soundsEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}sounds_enabled'],
      )!,
      hapticsEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}haptics_enabled'],
      )!,
      notificationDetailPreview: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}notification_detail_preview'],
      )!,
    );
  }

  @override
  $VaultMetaTableTable createAlias(String alias) {
    return $VaultMetaTableTable(attachedDatabase, alias);
  }
}

class VaultMetaTableData extends DataClass
    implements Insertable<VaultMetaTableData> {
  final String vaultId;
  final String ownerId;
  final String currencyCode;
  final int minorDigits;
  final BigInt lastCursor;
  final int restoreEpoch;
  final String vaultStatus;
  final bool hideAmounts;
  final String themePreference;
  final bool soundsEnabled;
  final bool hapticsEnabled;
  final bool notificationDetailPreview;
  const VaultMetaTableData({
    required this.vaultId,
    required this.ownerId,
    required this.currencyCode,
    required this.minorDigits,
    required this.lastCursor,
    required this.restoreEpoch,
    required this.vaultStatus,
    required this.hideAmounts,
    required this.themePreference,
    required this.soundsEnabled,
    required this.hapticsEnabled,
    required this.notificationDetailPreview,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['vault_id'] = Variable<String>(vaultId);
    map['owner_id'] = Variable<String>(ownerId);
    map['currency_code'] = Variable<String>(currencyCode);
    map['minor_digits'] = Variable<int>(minorDigits);
    map['last_cursor'] = Variable<BigInt>(lastCursor);
    map['restore_epoch'] = Variable<int>(restoreEpoch);
    map['vault_status'] = Variable<String>(vaultStatus);
    map['hide_amounts'] = Variable<bool>(hideAmounts);
    map['theme_preference'] = Variable<String>(themePreference);
    map['sounds_enabled'] = Variable<bool>(soundsEnabled);
    map['haptics_enabled'] = Variable<bool>(hapticsEnabled);
    map['notification_detail_preview'] = Variable<bool>(
      notificationDetailPreview,
    );
    return map;
  }

  VaultMetaTableCompanion toCompanion(bool nullToAbsent) {
    return VaultMetaTableCompanion(
      vaultId: Value(vaultId),
      ownerId: Value(ownerId),
      currencyCode: Value(currencyCode),
      minorDigits: Value(minorDigits),
      lastCursor: Value(lastCursor),
      restoreEpoch: Value(restoreEpoch),
      vaultStatus: Value(vaultStatus),
      hideAmounts: Value(hideAmounts),
      themePreference: Value(themePreference),
      soundsEnabled: Value(soundsEnabled),
      hapticsEnabled: Value(hapticsEnabled),
      notificationDetailPreview: Value(notificationDetailPreview),
    );
  }

  factory VaultMetaTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return VaultMetaTableData(
      vaultId: serializer.fromJson<String>(json['vaultId']),
      ownerId: serializer.fromJson<String>(json['ownerId']),
      currencyCode: serializer.fromJson<String>(json['currencyCode']),
      minorDigits: serializer.fromJson<int>(json['minorDigits']),
      lastCursor: serializer.fromJson<BigInt>(json['lastCursor']),
      restoreEpoch: serializer.fromJson<int>(json['restoreEpoch']),
      vaultStatus: serializer.fromJson<String>(json['vaultStatus']),
      hideAmounts: serializer.fromJson<bool>(json['hideAmounts']),
      themePreference: serializer.fromJson<String>(json['themePreference']),
      soundsEnabled: serializer.fromJson<bool>(json['soundsEnabled']),
      hapticsEnabled: serializer.fromJson<bool>(json['hapticsEnabled']),
      notificationDetailPreview: serializer.fromJson<bool>(
        json['notificationDetailPreview'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'vaultId': serializer.toJson<String>(vaultId),
      'ownerId': serializer.toJson<String>(ownerId),
      'currencyCode': serializer.toJson<String>(currencyCode),
      'minorDigits': serializer.toJson<int>(minorDigits),
      'lastCursor': serializer.toJson<BigInt>(lastCursor),
      'restoreEpoch': serializer.toJson<int>(restoreEpoch),
      'vaultStatus': serializer.toJson<String>(vaultStatus),
      'hideAmounts': serializer.toJson<bool>(hideAmounts),
      'themePreference': serializer.toJson<String>(themePreference),
      'soundsEnabled': serializer.toJson<bool>(soundsEnabled),
      'hapticsEnabled': serializer.toJson<bool>(hapticsEnabled),
      'notificationDetailPreview': serializer.toJson<bool>(
        notificationDetailPreview,
      ),
    };
  }

  VaultMetaTableData copyWith({
    String? vaultId,
    String? ownerId,
    String? currencyCode,
    int? minorDigits,
    BigInt? lastCursor,
    int? restoreEpoch,
    String? vaultStatus,
    bool? hideAmounts,
    String? themePreference,
    bool? soundsEnabled,
    bool? hapticsEnabled,
    bool? notificationDetailPreview,
  }) => VaultMetaTableData(
    vaultId: vaultId ?? this.vaultId,
    ownerId: ownerId ?? this.ownerId,
    currencyCode: currencyCode ?? this.currencyCode,
    minorDigits: minorDigits ?? this.minorDigits,
    lastCursor: lastCursor ?? this.lastCursor,
    restoreEpoch: restoreEpoch ?? this.restoreEpoch,
    vaultStatus: vaultStatus ?? this.vaultStatus,
    hideAmounts: hideAmounts ?? this.hideAmounts,
    themePreference: themePreference ?? this.themePreference,
    soundsEnabled: soundsEnabled ?? this.soundsEnabled,
    hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
    notificationDetailPreview:
        notificationDetailPreview ?? this.notificationDetailPreview,
  );
  VaultMetaTableData copyWithCompanion(VaultMetaTableCompanion data) {
    return VaultMetaTableData(
      vaultId: data.vaultId.present ? data.vaultId.value : this.vaultId,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
      currencyCode: data.currencyCode.present
          ? data.currencyCode.value
          : this.currencyCode,
      minorDigits: data.minorDigits.present
          ? data.minorDigits.value
          : this.minorDigits,
      lastCursor: data.lastCursor.present
          ? data.lastCursor.value
          : this.lastCursor,
      restoreEpoch: data.restoreEpoch.present
          ? data.restoreEpoch.value
          : this.restoreEpoch,
      vaultStatus: data.vaultStatus.present
          ? data.vaultStatus.value
          : this.vaultStatus,
      hideAmounts: data.hideAmounts.present
          ? data.hideAmounts.value
          : this.hideAmounts,
      themePreference: data.themePreference.present
          ? data.themePreference.value
          : this.themePreference,
      soundsEnabled: data.soundsEnabled.present
          ? data.soundsEnabled.value
          : this.soundsEnabled,
      hapticsEnabled: data.hapticsEnabled.present
          ? data.hapticsEnabled.value
          : this.hapticsEnabled,
      notificationDetailPreview: data.notificationDetailPreview.present
          ? data.notificationDetailPreview.value
          : this.notificationDetailPreview,
    );
  }

  @override
  String toString() {
    return (StringBuffer('VaultMetaTableData(')
          ..write('vaultId: $vaultId, ')
          ..write('ownerId: $ownerId, ')
          ..write('currencyCode: $currencyCode, ')
          ..write('minorDigits: $minorDigits, ')
          ..write('lastCursor: $lastCursor, ')
          ..write('restoreEpoch: $restoreEpoch, ')
          ..write('vaultStatus: $vaultStatus, ')
          ..write('hideAmounts: $hideAmounts, ')
          ..write('themePreference: $themePreference, ')
          ..write('soundsEnabled: $soundsEnabled, ')
          ..write('hapticsEnabled: $hapticsEnabled, ')
          ..write('notificationDetailPreview: $notificationDetailPreview')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    vaultId,
    ownerId,
    currencyCode,
    minorDigits,
    lastCursor,
    restoreEpoch,
    vaultStatus,
    hideAmounts,
    themePreference,
    soundsEnabled,
    hapticsEnabled,
    notificationDetailPreview,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is VaultMetaTableData &&
          other.vaultId == this.vaultId &&
          other.ownerId == this.ownerId &&
          other.currencyCode == this.currencyCode &&
          other.minorDigits == this.minorDigits &&
          other.lastCursor == this.lastCursor &&
          other.restoreEpoch == this.restoreEpoch &&
          other.vaultStatus == this.vaultStatus &&
          other.hideAmounts == this.hideAmounts &&
          other.themePreference == this.themePreference &&
          other.soundsEnabled == this.soundsEnabled &&
          other.hapticsEnabled == this.hapticsEnabled &&
          other.notificationDetailPreview == this.notificationDetailPreview);
}

class VaultMetaTableCompanion extends UpdateCompanion<VaultMetaTableData> {
  final Value<String> vaultId;
  final Value<String> ownerId;
  final Value<String> currencyCode;
  final Value<int> minorDigits;
  final Value<BigInt> lastCursor;
  final Value<int> restoreEpoch;
  final Value<String> vaultStatus;
  final Value<bool> hideAmounts;
  final Value<String> themePreference;
  final Value<bool> soundsEnabled;
  final Value<bool> hapticsEnabled;
  final Value<bool> notificationDetailPreview;
  final Value<int> rowid;
  const VaultMetaTableCompanion({
    this.vaultId = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.currencyCode = const Value.absent(),
    this.minorDigits = const Value.absent(),
    this.lastCursor = const Value.absent(),
    this.restoreEpoch = const Value.absent(),
    this.vaultStatus = const Value.absent(),
    this.hideAmounts = const Value.absent(),
    this.themePreference = const Value.absent(),
    this.soundsEnabled = const Value.absent(),
    this.hapticsEnabled = const Value.absent(),
    this.notificationDetailPreview = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  VaultMetaTableCompanion.insert({
    required String vaultId,
    required String ownerId,
    this.currencyCode = const Value.absent(),
    this.minorDigits = const Value.absent(),
    this.lastCursor = const Value.absent(),
    this.restoreEpoch = const Value.absent(),
    this.vaultStatus = const Value.absent(),
    this.hideAmounts = const Value.absent(),
    this.themePreference = const Value.absent(),
    this.soundsEnabled = const Value.absent(),
    this.hapticsEnabled = const Value.absent(),
    this.notificationDetailPreview = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : vaultId = Value(vaultId),
       ownerId = Value(ownerId);
  static Insertable<VaultMetaTableData> custom({
    Expression<String>? vaultId,
    Expression<String>? ownerId,
    Expression<String>? currencyCode,
    Expression<int>? minorDigits,
    Expression<BigInt>? lastCursor,
    Expression<int>? restoreEpoch,
    Expression<String>? vaultStatus,
    Expression<bool>? hideAmounts,
    Expression<String>? themePreference,
    Expression<bool>? soundsEnabled,
    Expression<bool>? hapticsEnabled,
    Expression<bool>? notificationDetailPreview,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (vaultId != null) 'vault_id': vaultId,
      if (ownerId != null) 'owner_id': ownerId,
      if (currencyCode != null) 'currency_code': currencyCode,
      if (minorDigits != null) 'minor_digits': minorDigits,
      if (lastCursor != null) 'last_cursor': lastCursor,
      if (restoreEpoch != null) 'restore_epoch': restoreEpoch,
      if (vaultStatus != null) 'vault_status': vaultStatus,
      if (hideAmounts != null) 'hide_amounts': hideAmounts,
      if (themePreference != null) 'theme_preference': themePreference,
      if (soundsEnabled != null) 'sounds_enabled': soundsEnabled,
      if (hapticsEnabled != null) 'haptics_enabled': hapticsEnabled,
      if (notificationDetailPreview != null)
        'notification_detail_preview': notificationDetailPreview,
      if (rowid != null) 'rowid': rowid,
    });
  }

  VaultMetaTableCompanion copyWith({
    Value<String>? vaultId,
    Value<String>? ownerId,
    Value<String>? currencyCode,
    Value<int>? minorDigits,
    Value<BigInt>? lastCursor,
    Value<int>? restoreEpoch,
    Value<String>? vaultStatus,
    Value<bool>? hideAmounts,
    Value<String>? themePreference,
    Value<bool>? soundsEnabled,
    Value<bool>? hapticsEnabled,
    Value<bool>? notificationDetailPreview,
    Value<int>? rowid,
  }) {
    return VaultMetaTableCompanion(
      vaultId: vaultId ?? this.vaultId,
      ownerId: ownerId ?? this.ownerId,
      currencyCode: currencyCode ?? this.currencyCode,
      minorDigits: minorDigits ?? this.minorDigits,
      lastCursor: lastCursor ?? this.lastCursor,
      restoreEpoch: restoreEpoch ?? this.restoreEpoch,
      vaultStatus: vaultStatus ?? this.vaultStatus,
      hideAmounts: hideAmounts ?? this.hideAmounts,
      themePreference: themePreference ?? this.themePreference,
      soundsEnabled: soundsEnabled ?? this.soundsEnabled,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      notificationDetailPreview:
          notificationDetailPreview ?? this.notificationDetailPreview,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (vaultId.present) {
      map['vault_id'] = Variable<String>(vaultId.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (currencyCode.present) {
      map['currency_code'] = Variable<String>(currencyCode.value);
    }
    if (minorDigits.present) {
      map['minor_digits'] = Variable<int>(minorDigits.value);
    }
    if (lastCursor.present) {
      map['last_cursor'] = Variable<BigInt>(lastCursor.value);
    }
    if (restoreEpoch.present) {
      map['restore_epoch'] = Variable<int>(restoreEpoch.value);
    }
    if (vaultStatus.present) {
      map['vault_status'] = Variable<String>(vaultStatus.value);
    }
    if (hideAmounts.present) {
      map['hide_amounts'] = Variable<bool>(hideAmounts.value);
    }
    if (themePreference.present) {
      map['theme_preference'] = Variable<String>(themePreference.value);
    }
    if (soundsEnabled.present) {
      map['sounds_enabled'] = Variable<bool>(soundsEnabled.value);
    }
    if (hapticsEnabled.present) {
      map['haptics_enabled'] = Variable<bool>(hapticsEnabled.value);
    }
    if (notificationDetailPreview.present) {
      map['notification_detail_preview'] = Variable<bool>(
        notificationDetailPreview.value,
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('VaultMetaTableCompanion(')
          ..write('vaultId: $vaultId, ')
          ..write('ownerId: $ownerId, ')
          ..write('currencyCode: $currencyCode, ')
          ..write('minorDigits: $minorDigits, ')
          ..write('lastCursor: $lastCursor, ')
          ..write('restoreEpoch: $restoreEpoch, ')
          ..write('vaultStatus: $vaultStatus, ')
          ..write('hideAmounts: $hideAmounts, ')
          ..write('themePreference: $themePreference, ')
          ..write('soundsEnabled: $soundsEnabled, ')
          ..write('hapticsEnabled: $hapticsEnabled, ')
          ..write('notificationDetailPreview: $notificationDetailPreview, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AccountsTableTable extends AccountsTable
    with TableInfo<$AccountsTableTable, AccountsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AccountsTableTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _balanceMinorMeta = const VerificationMeta(
    'balanceMinor',
  );
  @override
  late final GeneratedColumn<BigInt> balanceMinor = GeneratedColumn<BigInt>(
    'balance_minor',
    aliasedName,
    false,
    type: DriftSqlType.bigInt,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _openingDateMeta = const VerificationMeta(
    'openingDate',
  );
  @override
  late final GeneratedColumn<String> openingDate = GeneratedColumn<String>(
    'opening_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastValuationDateMeta = const VerificationMeta(
    'lastValuationDate',
  );
  @override
  late final GeneratedColumn<String> lastValuationDate =
      GeneratedColumn<String>(
        'last_valuation_date',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _archivedMeta = const VerificationMeta(
    'archived',
  );
  @override
  late final GeneratedColumn<bool> archived = GeneratedColumn<bool>(
    'archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("archived" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _revisionMeta = const VerificationMeta(
    'revision',
  );
  @override
  late final GeneratedColumn<int> revision = GeneratedColumn<int>(
    'revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    kind,
    balanceMinor,
    openingDate,
    lastValuationDate,
    archived,
    revision,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'accounts_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<AccountsTableData> instance, {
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
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('balance_minor')) {
      context.handle(
        _balanceMinorMeta,
        balanceMinor.isAcceptableOrUnknown(
          data['balance_minor']!,
          _balanceMinorMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_balanceMinorMeta);
    }
    if (data.containsKey('opening_date')) {
      context.handle(
        _openingDateMeta,
        openingDate.isAcceptableOrUnknown(
          data['opening_date']!,
          _openingDateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_openingDateMeta);
    }
    if (data.containsKey('last_valuation_date')) {
      context.handle(
        _lastValuationDateMeta,
        lastValuationDate.isAcceptableOrUnknown(
          data['last_valuation_date']!,
          _lastValuationDateMeta,
        ),
      );
    }
    if (data.containsKey('archived')) {
      context.handle(
        _archivedMeta,
        archived.isAcceptableOrUnknown(data['archived']!, _archivedMeta),
      );
    }
    if (data.containsKey('revision')) {
      context.handle(
        _revisionMeta,
        revision.isAcceptableOrUnknown(data['revision']!, _revisionMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AccountsTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AccountsTableData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      balanceMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.bigInt,
        data['${effectivePrefix}balance_minor'],
      )!,
      openingDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}opening_date'],
      )!,
      lastValuationDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_valuation_date'],
      ),
      archived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}archived'],
      )!,
      revision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}revision'],
      )!,
    );
  }

  @override
  $AccountsTableTable createAlias(String alias) {
    return $AccountsTableTable(attachedDatabase, alias);
  }
}

class AccountsTableData extends DataClass
    implements Insertable<AccountsTableData> {
  final String id;
  final String name;
  final String kind;
  final BigInt balanceMinor;
  final String openingDate;
  final String? lastValuationDate;
  final bool archived;
  final int revision;
  const AccountsTableData({
    required this.id,
    required this.name,
    required this.kind,
    required this.balanceMinor,
    required this.openingDate,
    this.lastValuationDate,
    required this.archived,
    required this.revision,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['kind'] = Variable<String>(kind);
    map['balance_minor'] = Variable<BigInt>(balanceMinor);
    map['opening_date'] = Variable<String>(openingDate);
    if (!nullToAbsent || lastValuationDate != null) {
      map['last_valuation_date'] = Variable<String>(lastValuationDate);
    }
    map['archived'] = Variable<bool>(archived);
    map['revision'] = Variable<int>(revision);
    return map;
  }

  AccountsTableCompanion toCompanion(bool nullToAbsent) {
    return AccountsTableCompanion(
      id: Value(id),
      name: Value(name),
      kind: Value(kind),
      balanceMinor: Value(balanceMinor),
      openingDate: Value(openingDate),
      lastValuationDate: lastValuationDate == null && nullToAbsent
          ? const Value.absent()
          : Value(lastValuationDate),
      archived: Value(archived),
      revision: Value(revision),
    );
  }

  factory AccountsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AccountsTableData(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      kind: serializer.fromJson<String>(json['kind']),
      balanceMinor: serializer.fromJson<BigInt>(json['balanceMinor']),
      openingDate: serializer.fromJson<String>(json['openingDate']),
      lastValuationDate: serializer.fromJson<String?>(
        json['lastValuationDate'],
      ),
      archived: serializer.fromJson<bool>(json['archived']),
      revision: serializer.fromJson<int>(json['revision']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'kind': serializer.toJson<String>(kind),
      'balanceMinor': serializer.toJson<BigInt>(balanceMinor),
      'openingDate': serializer.toJson<String>(openingDate),
      'lastValuationDate': serializer.toJson<String?>(lastValuationDate),
      'archived': serializer.toJson<bool>(archived),
      'revision': serializer.toJson<int>(revision),
    };
  }

  AccountsTableData copyWith({
    String? id,
    String? name,
    String? kind,
    BigInt? balanceMinor,
    String? openingDate,
    Value<String?> lastValuationDate = const Value.absent(),
    bool? archived,
    int? revision,
  }) => AccountsTableData(
    id: id ?? this.id,
    name: name ?? this.name,
    kind: kind ?? this.kind,
    balanceMinor: balanceMinor ?? this.balanceMinor,
    openingDate: openingDate ?? this.openingDate,
    lastValuationDate: lastValuationDate.present
        ? lastValuationDate.value
        : this.lastValuationDate,
    archived: archived ?? this.archived,
    revision: revision ?? this.revision,
  );
  AccountsTableData copyWithCompanion(AccountsTableCompanion data) {
    return AccountsTableData(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      kind: data.kind.present ? data.kind.value : this.kind,
      balanceMinor: data.balanceMinor.present
          ? data.balanceMinor.value
          : this.balanceMinor,
      openingDate: data.openingDate.present
          ? data.openingDate.value
          : this.openingDate,
      lastValuationDate: data.lastValuationDate.present
          ? data.lastValuationDate.value
          : this.lastValuationDate,
      archived: data.archived.present ? data.archived.value : this.archived,
      revision: data.revision.present ? data.revision.value : this.revision,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AccountsTableData(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('kind: $kind, ')
          ..write('balanceMinor: $balanceMinor, ')
          ..write('openingDate: $openingDate, ')
          ..write('lastValuationDate: $lastValuationDate, ')
          ..write('archived: $archived, ')
          ..write('revision: $revision')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    kind,
    balanceMinor,
    openingDate,
    lastValuationDate,
    archived,
    revision,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AccountsTableData &&
          other.id == this.id &&
          other.name == this.name &&
          other.kind == this.kind &&
          other.balanceMinor == this.balanceMinor &&
          other.openingDate == this.openingDate &&
          other.lastValuationDate == this.lastValuationDate &&
          other.archived == this.archived &&
          other.revision == this.revision);
}

class AccountsTableCompanion extends UpdateCompanion<AccountsTableData> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> kind;
  final Value<BigInt> balanceMinor;
  final Value<String> openingDate;
  final Value<String?> lastValuationDate;
  final Value<bool> archived;
  final Value<int> revision;
  final Value<int> rowid;
  const AccountsTableCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.kind = const Value.absent(),
    this.balanceMinor = const Value.absent(),
    this.openingDate = const Value.absent(),
    this.lastValuationDate = const Value.absent(),
    this.archived = const Value.absent(),
    this.revision = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AccountsTableCompanion.insert({
    required String id,
    required String name,
    required String kind,
    required BigInt balanceMinor,
    required String openingDate,
    this.lastValuationDate = const Value.absent(),
    this.archived = const Value.absent(),
    this.revision = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       kind = Value(kind),
       balanceMinor = Value(balanceMinor),
       openingDate = Value(openingDate);
  static Insertable<AccountsTableData> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? kind,
    Expression<BigInt>? balanceMinor,
    Expression<String>? openingDate,
    Expression<String>? lastValuationDate,
    Expression<bool>? archived,
    Expression<int>? revision,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (kind != null) 'kind': kind,
      if (balanceMinor != null) 'balance_minor': balanceMinor,
      if (openingDate != null) 'opening_date': openingDate,
      if (lastValuationDate != null) 'last_valuation_date': lastValuationDate,
      if (archived != null) 'archived': archived,
      if (revision != null) 'revision': revision,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AccountsTableCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? kind,
    Value<BigInt>? balanceMinor,
    Value<String>? openingDate,
    Value<String?>? lastValuationDate,
    Value<bool>? archived,
    Value<int>? revision,
    Value<int>? rowid,
  }) {
    return AccountsTableCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      balanceMinor: balanceMinor ?? this.balanceMinor,
      openingDate: openingDate ?? this.openingDate,
      lastValuationDate: lastValuationDate ?? this.lastValuationDate,
      archived: archived ?? this.archived,
      revision: revision ?? this.revision,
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
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (balanceMinor.present) {
      map['balance_minor'] = Variable<BigInt>(balanceMinor.value);
    }
    if (openingDate.present) {
      map['opening_date'] = Variable<String>(openingDate.value);
    }
    if (lastValuationDate.present) {
      map['last_valuation_date'] = Variable<String>(lastValuationDate.value);
    }
    if (archived.present) {
      map['archived'] = Variable<bool>(archived.value);
    }
    if (revision.present) {
      map['revision'] = Variable<int>(revision.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AccountsTableCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('kind: $kind, ')
          ..write('balanceMinor: $balanceMinor, ')
          ..write('openingDate: $openingDate, ')
          ..write('lastValuationDate: $lastValuationDate, ')
          ..write('archived: $archived, ')
          ..write('revision: $revision, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PeopleTableTable extends PeopleTable
    with TableInfo<$PeopleTableTable, PeopleTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PeopleTableTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _relationshipMeta = const VerificationMeta(
    'relationship',
  );
  @override
  late final GeneratedColumn<String> relationship = GeneratedColumn<String>(
    'relationship',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _avatarColorHexMeta = const VerificationMeta(
    'avatarColorHex',
  );
  @override
  late final GeneratedColumn<String> avatarColorHex = GeneratedColumn<String>(
    'avatar_color_hex',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _avatarSeedMeta = const VerificationMeta(
    'avatarSeed',
  );
  @override
  late final GeneratedColumn<int> avatarSeed = GeneratedColumn<int>(
    'avatar_seed',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _photoPathMeta = const VerificationMeta(
    'photoPath',
  );
  @override
  late final GeneratedColumn<String> photoPath = GeneratedColumn<String>(
    'photo_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _archivedMeta = const VerificationMeta(
    'archived',
  );
  @override
  late final GeneratedColumn<bool> archived = GeneratedColumn<bool>(
    'archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("archived" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _revisionMeta = const VerificationMeta(
    'revision',
  );
  @override
  late final GeneratedColumn<int> revision = GeneratedColumn<int>(
    'revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    relationship,
    avatarColorHex,
    avatarSeed,
    photoPath,
    archived,
    revision,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'people_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<PeopleTableData> instance, {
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
    if (data.containsKey('relationship')) {
      context.handle(
        _relationshipMeta,
        relationship.isAcceptableOrUnknown(
          data['relationship']!,
          _relationshipMeta,
        ),
      );
    }
    if (data.containsKey('avatar_color_hex')) {
      context.handle(
        _avatarColorHexMeta,
        avatarColorHex.isAcceptableOrUnknown(
          data['avatar_color_hex']!,
          _avatarColorHexMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_avatarColorHexMeta);
    }
    if (data.containsKey('avatar_seed')) {
      context.handle(
        _avatarSeedMeta,
        avatarSeed.isAcceptableOrUnknown(data['avatar_seed']!, _avatarSeedMeta),
      );
    } else if (isInserting) {
      context.missing(_avatarSeedMeta);
    }
    if (data.containsKey('photo_path')) {
      context.handle(
        _photoPathMeta,
        photoPath.isAcceptableOrUnknown(data['photo_path']!, _photoPathMeta),
      );
    }
    if (data.containsKey('archived')) {
      context.handle(
        _archivedMeta,
        archived.isAcceptableOrUnknown(data['archived']!, _archivedMeta),
      );
    }
    if (data.containsKey('revision')) {
      context.handle(
        _revisionMeta,
        revision.isAcceptableOrUnknown(data['revision']!, _revisionMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PeopleTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PeopleTableData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      relationship: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}relationship'],
      )!,
      avatarColorHex: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}avatar_color_hex'],
      )!,
      avatarSeed: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}avatar_seed'],
      )!,
      photoPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}photo_path'],
      ),
      archived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}archived'],
      )!,
      revision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}revision'],
      )!,
    );
  }

  @override
  $PeopleTableTable createAlias(String alias) {
    return $PeopleTableTable(attachedDatabase, alias);
  }
}

class PeopleTableData extends DataClass implements Insertable<PeopleTableData> {
  final String id;
  final String name;
  final String relationship;
  final String avatarColorHex;
  final int avatarSeed;
  final String? photoPath;
  final bool archived;
  final int revision;
  const PeopleTableData({
    required this.id,
    required this.name,
    required this.relationship,
    required this.avatarColorHex,
    required this.avatarSeed,
    this.photoPath,
    required this.archived,
    required this.revision,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['relationship'] = Variable<String>(relationship);
    map['avatar_color_hex'] = Variable<String>(avatarColorHex);
    map['avatar_seed'] = Variable<int>(avatarSeed);
    if (!nullToAbsent || photoPath != null) {
      map['photo_path'] = Variable<String>(photoPath);
    }
    map['archived'] = Variable<bool>(archived);
    map['revision'] = Variable<int>(revision);
    return map;
  }

  PeopleTableCompanion toCompanion(bool nullToAbsent) {
    return PeopleTableCompanion(
      id: Value(id),
      name: Value(name),
      relationship: Value(relationship),
      avatarColorHex: Value(avatarColorHex),
      avatarSeed: Value(avatarSeed),
      photoPath: photoPath == null && nullToAbsent
          ? const Value.absent()
          : Value(photoPath),
      archived: Value(archived),
      revision: Value(revision),
    );
  }

  factory PeopleTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PeopleTableData(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      relationship: serializer.fromJson<String>(json['relationship']),
      avatarColorHex: serializer.fromJson<String>(json['avatarColorHex']),
      avatarSeed: serializer.fromJson<int>(json['avatarSeed']),
      photoPath: serializer.fromJson<String?>(json['photoPath']),
      archived: serializer.fromJson<bool>(json['archived']),
      revision: serializer.fromJson<int>(json['revision']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'relationship': serializer.toJson<String>(relationship),
      'avatarColorHex': serializer.toJson<String>(avatarColorHex),
      'avatarSeed': serializer.toJson<int>(avatarSeed),
      'photoPath': serializer.toJson<String?>(photoPath),
      'archived': serializer.toJson<bool>(archived),
      'revision': serializer.toJson<int>(revision),
    };
  }

  PeopleTableData copyWith({
    String? id,
    String? name,
    String? relationship,
    String? avatarColorHex,
    int? avatarSeed,
    Value<String?> photoPath = const Value.absent(),
    bool? archived,
    int? revision,
  }) => PeopleTableData(
    id: id ?? this.id,
    name: name ?? this.name,
    relationship: relationship ?? this.relationship,
    avatarColorHex: avatarColorHex ?? this.avatarColorHex,
    avatarSeed: avatarSeed ?? this.avatarSeed,
    photoPath: photoPath.present ? photoPath.value : this.photoPath,
    archived: archived ?? this.archived,
    revision: revision ?? this.revision,
  );
  PeopleTableData copyWithCompanion(PeopleTableCompanion data) {
    return PeopleTableData(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      relationship: data.relationship.present
          ? data.relationship.value
          : this.relationship,
      avatarColorHex: data.avatarColorHex.present
          ? data.avatarColorHex.value
          : this.avatarColorHex,
      avatarSeed: data.avatarSeed.present
          ? data.avatarSeed.value
          : this.avatarSeed,
      photoPath: data.photoPath.present ? data.photoPath.value : this.photoPath,
      archived: data.archived.present ? data.archived.value : this.archived,
      revision: data.revision.present ? data.revision.value : this.revision,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PeopleTableData(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('relationship: $relationship, ')
          ..write('avatarColorHex: $avatarColorHex, ')
          ..write('avatarSeed: $avatarSeed, ')
          ..write('photoPath: $photoPath, ')
          ..write('archived: $archived, ')
          ..write('revision: $revision')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    relationship,
    avatarColorHex,
    avatarSeed,
    photoPath,
    archived,
    revision,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PeopleTableData &&
          other.id == this.id &&
          other.name == this.name &&
          other.relationship == this.relationship &&
          other.avatarColorHex == this.avatarColorHex &&
          other.avatarSeed == this.avatarSeed &&
          other.photoPath == this.photoPath &&
          other.archived == this.archived &&
          other.revision == this.revision);
}

class PeopleTableCompanion extends UpdateCompanion<PeopleTableData> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> relationship;
  final Value<String> avatarColorHex;
  final Value<int> avatarSeed;
  final Value<String?> photoPath;
  final Value<bool> archived;
  final Value<int> revision;
  final Value<int> rowid;
  const PeopleTableCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.relationship = const Value.absent(),
    this.avatarColorHex = const Value.absent(),
    this.avatarSeed = const Value.absent(),
    this.photoPath = const Value.absent(),
    this.archived = const Value.absent(),
    this.revision = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PeopleTableCompanion.insert({
    required String id,
    required String name,
    this.relationship = const Value.absent(),
    required String avatarColorHex,
    required int avatarSeed,
    this.photoPath = const Value.absent(),
    this.archived = const Value.absent(),
    this.revision = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       avatarColorHex = Value(avatarColorHex),
       avatarSeed = Value(avatarSeed);
  static Insertable<PeopleTableData> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? relationship,
    Expression<String>? avatarColorHex,
    Expression<int>? avatarSeed,
    Expression<String>? photoPath,
    Expression<bool>? archived,
    Expression<int>? revision,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (relationship != null) 'relationship': relationship,
      if (avatarColorHex != null) 'avatar_color_hex': avatarColorHex,
      if (avatarSeed != null) 'avatar_seed': avatarSeed,
      if (photoPath != null) 'photo_path': photoPath,
      if (archived != null) 'archived': archived,
      if (revision != null) 'revision': revision,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PeopleTableCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? relationship,
    Value<String>? avatarColorHex,
    Value<int>? avatarSeed,
    Value<String?>? photoPath,
    Value<bool>? archived,
    Value<int>? revision,
    Value<int>? rowid,
  }) {
    return PeopleTableCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      relationship: relationship ?? this.relationship,
      avatarColorHex: avatarColorHex ?? this.avatarColorHex,
      avatarSeed: avatarSeed ?? this.avatarSeed,
      photoPath: photoPath ?? this.photoPath,
      archived: archived ?? this.archived,
      revision: revision ?? this.revision,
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
    if (relationship.present) {
      map['relationship'] = Variable<String>(relationship.value);
    }
    if (avatarColorHex.present) {
      map['avatar_color_hex'] = Variable<String>(avatarColorHex.value);
    }
    if (avatarSeed.present) {
      map['avatar_seed'] = Variable<int>(avatarSeed.value);
    }
    if (photoPath.present) {
      map['photo_path'] = Variable<String>(photoPath.value);
    }
    if (archived.present) {
      map['archived'] = Variable<bool>(archived.value);
    }
    if (revision.present) {
      map['revision'] = Variable<int>(revision.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PeopleTableCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('relationship: $relationship, ')
          ..write('avatarColorHex: $avatarColorHex, ')
          ..write('avatarSeed: $avatarSeed, ')
          ..write('photoPath: $photoPath, ')
          ..write('archived: $archived, ')
          ..write('revision: $revision, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ObligationsTableTable extends ObligationsTable
    with TableInfo<$ObligationsTableTable, ObligationsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ObligationsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _personIdMeta = const VerificationMeta(
    'personId',
  );
  @override
  late final GeneratedColumn<String> personId = GeneratedColumn<String>(
    'person_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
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
  static const VerificationMeta _directionMeta = const VerificationMeta(
    'direction',
  );
  @override
  late final GeneratedColumn<String> direction = GeneratedColumn<String>(
    'direction',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  @override
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
    'origin',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originalMinorMeta = const VerificationMeta(
    'originalMinor',
  );
  @override
  late final GeneratedColumn<BigInt> originalMinor = GeneratedColumn<BigInt>(
    'original_minor',
    aliasedName,
    false,
    type: DriftSqlType.bigInt,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _remainingMinorMeta = const VerificationMeta(
    'remainingMinor',
  );
  @override
  late final GeneratedColumn<BigInt> remainingMinor = GeneratedColumn<BigInt>(
    'remaining_minor',
    aliasedName,
    false,
    type: DriftSqlType.bigInt,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdDateMeta = const VerificationMeta(
    'createdDate',
  );
  @override
  late final GeneratedColumn<String> createdDate = GeneratedColumn<String>(
    'created_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dueDateMeta = const VerificationMeta(
    'dueDate',
  );
  @override
  late final GeneratedColumn<String> dueDate = GeneratedColumn<String>(
    'due_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _defaultCategoryIdMeta = const VerificationMeta(
    'defaultCategoryId',
  );
  @override
  late final GeneratedColumn<String> defaultCategoryId =
      GeneratedColumn<String>(
        'default_category_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _archivedMeta = const VerificationMeta(
    'archived',
  );
  @override
  late final GeneratedColumn<bool> archived = GeneratedColumn<bool>(
    'archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("archived" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _revisionMeta = const VerificationMeta(
    'revision',
  );
  @override
  late final GeneratedColumn<int> revision = GeneratedColumn<int>(
    'revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _createdSeqMeta = const VerificationMeta(
    'createdSeq',
  );
  @override
  late final GeneratedColumn<int> createdSeq = GeneratedColumn<int>(
    'created_seq',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    personId,
    title,
    direction,
    origin,
    originalMinor,
    remainingMinor,
    createdDate,
    dueDate,
    defaultCategoryId,
    archived,
    revision,
    createdSeq,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'obligations_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<ObligationsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('person_id')) {
      context.handle(
        _personIdMeta,
        personId.isAcceptableOrUnknown(data['person_id']!, _personIdMeta),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('direction')) {
      context.handle(
        _directionMeta,
        direction.isAcceptableOrUnknown(data['direction']!, _directionMeta),
      );
    } else if (isInserting) {
      context.missing(_directionMeta);
    }
    if (data.containsKey('origin')) {
      context.handle(
        _originMeta,
        origin.isAcceptableOrUnknown(data['origin']!, _originMeta),
      );
    } else if (isInserting) {
      context.missing(_originMeta);
    }
    if (data.containsKey('original_minor')) {
      context.handle(
        _originalMinorMeta,
        originalMinor.isAcceptableOrUnknown(
          data['original_minor']!,
          _originalMinorMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_originalMinorMeta);
    }
    if (data.containsKey('remaining_minor')) {
      context.handle(
        _remainingMinorMeta,
        remainingMinor.isAcceptableOrUnknown(
          data['remaining_minor']!,
          _remainingMinorMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_remainingMinorMeta);
    }
    if (data.containsKey('created_date')) {
      context.handle(
        _createdDateMeta,
        createdDate.isAcceptableOrUnknown(
          data['created_date']!,
          _createdDateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdDateMeta);
    }
    if (data.containsKey('due_date')) {
      context.handle(
        _dueDateMeta,
        dueDate.isAcceptableOrUnknown(data['due_date']!, _dueDateMeta),
      );
    }
    if (data.containsKey('default_category_id')) {
      context.handle(
        _defaultCategoryIdMeta,
        defaultCategoryId.isAcceptableOrUnknown(
          data['default_category_id']!,
          _defaultCategoryIdMeta,
        ),
      );
    }
    if (data.containsKey('archived')) {
      context.handle(
        _archivedMeta,
        archived.isAcceptableOrUnknown(data['archived']!, _archivedMeta),
      );
    }
    if (data.containsKey('revision')) {
      context.handle(
        _revisionMeta,
        revision.isAcceptableOrUnknown(data['revision']!, _revisionMeta),
      );
    }
    if (data.containsKey('created_seq')) {
      context.handle(
        _createdSeqMeta,
        createdSeq.isAcceptableOrUnknown(data['created_seq']!, _createdSeqMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ObligationsTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ObligationsTableData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      personId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}person_id'],
      ),
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      direction: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}direction'],
      )!,
      origin: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin'],
      )!,
      originalMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.bigInt,
        data['${effectivePrefix}original_minor'],
      )!,
      remainingMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.bigInt,
        data['${effectivePrefix}remaining_minor'],
      )!,
      createdDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_date'],
      )!,
      dueDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}due_date'],
      ),
      defaultCategoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}default_category_id'],
      ),
      archived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}archived'],
      )!,
      revision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}revision'],
      )!,
      createdSeq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_seq'],
      )!,
    );
  }

  @override
  $ObligationsTableTable createAlias(String alias) {
    return $ObligationsTableTable(attachedDatabase, alias);
  }
}

class ObligationsTableData extends DataClass
    implements Insertable<ObligationsTableData> {
  final String id;
  final String? personId;
  final String title;
  final String direction;
  final String origin;
  final BigInt originalMinor;
  final BigInt remainingMinor;
  final String createdDate;
  final String? dueDate;
  final String? defaultCategoryId;
  final bool archived;
  final int revision;
  final int createdSeq;
  const ObligationsTableData({
    required this.id,
    this.personId,
    required this.title,
    required this.direction,
    required this.origin,
    required this.originalMinor,
    required this.remainingMinor,
    required this.createdDate,
    this.dueDate,
    this.defaultCategoryId,
    required this.archived,
    required this.revision,
    required this.createdSeq,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || personId != null) {
      map['person_id'] = Variable<String>(personId);
    }
    map['title'] = Variable<String>(title);
    map['direction'] = Variable<String>(direction);
    map['origin'] = Variable<String>(origin);
    map['original_minor'] = Variable<BigInt>(originalMinor);
    map['remaining_minor'] = Variable<BigInt>(remainingMinor);
    map['created_date'] = Variable<String>(createdDate);
    if (!nullToAbsent || dueDate != null) {
      map['due_date'] = Variable<String>(dueDate);
    }
    if (!nullToAbsent || defaultCategoryId != null) {
      map['default_category_id'] = Variable<String>(defaultCategoryId);
    }
    map['archived'] = Variable<bool>(archived);
    map['revision'] = Variable<int>(revision);
    map['created_seq'] = Variable<int>(createdSeq);
    return map;
  }

  ObligationsTableCompanion toCompanion(bool nullToAbsent) {
    return ObligationsTableCompanion(
      id: Value(id),
      personId: personId == null && nullToAbsent
          ? const Value.absent()
          : Value(personId),
      title: Value(title),
      direction: Value(direction),
      origin: Value(origin),
      originalMinor: Value(originalMinor),
      remainingMinor: Value(remainingMinor),
      createdDate: Value(createdDate),
      dueDate: dueDate == null && nullToAbsent
          ? const Value.absent()
          : Value(dueDate),
      defaultCategoryId: defaultCategoryId == null && nullToAbsent
          ? const Value.absent()
          : Value(defaultCategoryId),
      archived: Value(archived),
      revision: Value(revision),
      createdSeq: Value(createdSeq),
    );
  }

  factory ObligationsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ObligationsTableData(
      id: serializer.fromJson<String>(json['id']),
      personId: serializer.fromJson<String?>(json['personId']),
      title: serializer.fromJson<String>(json['title']),
      direction: serializer.fromJson<String>(json['direction']),
      origin: serializer.fromJson<String>(json['origin']),
      originalMinor: serializer.fromJson<BigInt>(json['originalMinor']),
      remainingMinor: serializer.fromJson<BigInt>(json['remainingMinor']),
      createdDate: serializer.fromJson<String>(json['createdDate']),
      dueDate: serializer.fromJson<String?>(json['dueDate']),
      defaultCategoryId: serializer.fromJson<String?>(
        json['defaultCategoryId'],
      ),
      archived: serializer.fromJson<bool>(json['archived']),
      revision: serializer.fromJson<int>(json['revision']),
      createdSeq: serializer.fromJson<int>(json['createdSeq']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'personId': serializer.toJson<String?>(personId),
      'title': serializer.toJson<String>(title),
      'direction': serializer.toJson<String>(direction),
      'origin': serializer.toJson<String>(origin),
      'originalMinor': serializer.toJson<BigInt>(originalMinor),
      'remainingMinor': serializer.toJson<BigInt>(remainingMinor),
      'createdDate': serializer.toJson<String>(createdDate),
      'dueDate': serializer.toJson<String?>(dueDate),
      'defaultCategoryId': serializer.toJson<String?>(defaultCategoryId),
      'archived': serializer.toJson<bool>(archived),
      'revision': serializer.toJson<int>(revision),
      'createdSeq': serializer.toJson<int>(createdSeq),
    };
  }

  ObligationsTableData copyWith({
    String? id,
    Value<String?> personId = const Value.absent(),
    String? title,
    String? direction,
    String? origin,
    BigInt? originalMinor,
    BigInt? remainingMinor,
    String? createdDate,
    Value<String?> dueDate = const Value.absent(),
    Value<String?> defaultCategoryId = const Value.absent(),
    bool? archived,
    int? revision,
    int? createdSeq,
  }) => ObligationsTableData(
    id: id ?? this.id,
    personId: personId.present ? personId.value : this.personId,
    title: title ?? this.title,
    direction: direction ?? this.direction,
    origin: origin ?? this.origin,
    originalMinor: originalMinor ?? this.originalMinor,
    remainingMinor: remainingMinor ?? this.remainingMinor,
    createdDate: createdDate ?? this.createdDate,
    dueDate: dueDate.present ? dueDate.value : this.dueDate,
    defaultCategoryId: defaultCategoryId.present
        ? defaultCategoryId.value
        : this.defaultCategoryId,
    archived: archived ?? this.archived,
    revision: revision ?? this.revision,
    createdSeq: createdSeq ?? this.createdSeq,
  );
  ObligationsTableData copyWithCompanion(ObligationsTableCompanion data) {
    return ObligationsTableData(
      id: data.id.present ? data.id.value : this.id,
      personId: data.personId.present ? data.personId.value : this.personId,
      title: data.title.present ? data.title.value : this.title,
      direction: data.direction.present ? data.direction.value : this.direction,
      origin: data.origin.present ? data.origin.value : this.origin,
      originalMinor: data.originalMinor.present
          ? data.originalMinor.value
          : this.originalMinor,
      remainingMinor: data.remainingMinor.present
          ? data.remainingMinor.value
          : this.remainingMinor,
      createdDate: data.createdDate.present
          ? data.createdDate.value
          : this.createdDate,
      dueDate: data.dueDate.present ? data.dueDate.value : this.dueDate,
      defaultCategoryId: data.defaultCategoryId.present
          ? data.defaultCategoryId.value
          : this.defaultCategoryId,
      archived: data.archived.present ? data.archived.value : this.archived,
      revision: data.revision.present ? data.revision.value : this.revision,
      createdSeq: data.createdSeq.present
          ? data.createdSeq.value
          : this.createdSeq,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ObligationsTableData(')
          ..write('id: $id, ')
          ..write('personId: $personId, ')
          ..write('title: $title, ')
          ..write('direction: $direction, ')
          ..write('origin: $origin, ')
          ..write('originalMinor: $originalMinor, ')
          ..write('remainingMinor: $remainingMinor, ')
          ..write('createdDate: $createdDate, ')
          ..write('dueDate: $dueDate, ')
          ..write('defaultCategoryId: $defaultCategoryId, ')
          ..write('archived: $archived, ')
          ..write('revision: $revision, ')
          ..write('createdSeq: $createdSeq')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    personId,
    title,
    direction,
    origin,
    originalMinor,
    remainingMinor,
    createdDate,
    dueDate,
    defaultCategoryId,
    archived,
    revision,
    createdSeq,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ObligationsTableData &&
          other.id == this.id &&
          other.personId == this.personId &&
          other.title == this.title &&
          other.direction == this.direction &&
          other.origin == this.origin &&
          other.originalMinor == this.originalMinor &&
          other.remainingMinor == this.remainingMinor &&
          other.createdDate == this.createdDate &&
          other.dueDate == this.dueDate &&
          other.defaultCategoryId == this.defaultCategoryId &&
          other.archived == this.archived &&
          other.revision == this.revision &&
          other.createdSeq == this.createdSeq);
}

class ObligationsTableCompanion extends UpdateCompanion<ObligationsTableData> {
  final Value<String> id;
  final Value<String?> personId;
  final Value<String> title;
  final Value<String> direction;
  final Value<String> origin;
  final Value<BigInt> originalMinor;
  final Value<BigInt> remainingMinor;
  final Value<String> createdDate;
  final Value<String?> dueDate;
  final Value<String?> defaultCategoryId;
  final Value<bool> archived;
  final Value<int> revision;
  final Value<int> createdSeq;
  final Value<int> rowid;
  const ObligationsTableCompanion({
    this.id = const Value.absent(),
    this.personId = const Value.absent(),
    this.title = const Value.absent(),
    this.direction = const Value.absent(),
    this.origin = const Value.absent(),
    this.originalMinor = const Value.absent(),
    this.remainingMinor = const Value.absent(),
    this.createdDate = const Value.absent(),
    this.dueDate = const Value.absent(),
    this.defaultCategoryId = const Value.absent(),
    this.archived = const Value.absent(),
    this.revision = const Value.absent(),
    this.createdSeq = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ObligationsTableCompanion.insert({
    required String id,
    this.personId = const Value.absent(),
    required String title,
    required String direction,
    required String origin,
    required BigInt originalMinor,
    required BigInt remainingMinor,
    required String createdDate,
    this.dueDate = const Value.absent(),
    this.defaultCategoryId = const Value.absent(),
    this.archived = const Value.absent(),
    this.revision = const Value.absent(),
    this.createdSeq = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title),
       direction = Value(direction),
       origin = Value(origin),
       originalMinor = Value(originalMinor),
       remainingMinor = Value(remainingMinor),
       createdDate = Value(createdDate);
  static Insertable<ObligationsTableData> custom({
    Expression<String>? id,
    Expression<String>? personId,
    Expression<String>? title,
    Expression<String>? direction,
    Expression<String>? origin,
    Expression<BigInt>? originalMinor,
    Expression<BigInt>? remainingMinor,
    Expression<String>? createdDate,
    Expression<String>? dueDate,
    Expression<String>? defaultCategoryId,
    Expression<bool>? archived,
    Expression<int>? revision,
    Expression<int>? createdSeq,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (personId != null) 'person_id': personId,
      if (title != null) 'title': title,
      if (direction != null) 'direction': direction,
      if (origin != null) 'origin': origin,
      if (originalMinor != null) 'original_minor': originalMinor,
      if (remainingMinor != null) 'remaining_minor': remainingMinor,
      if (createdDate != null) 'created_date': createdDate,
      if (dueDate != null) 'due_date': dueDate,
      if (defaultCategoryId != null) 'default_category_id': defaultCategoryId,
      if (archived != null) 'archived': archived,
      if (revision != null) 'revision': revision,
      if (createdSeq != null) 'created_seq': createdSeq,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ObligationsTableCompanion copyWith({
    Value<String>? id,
    Value<String?>? personId,
    Value<String>? title,
    Value<String>? direction,
    Value<String>? origin,
    Value<BigInt>? originalMinor,
    Value<BigInt>? remainingMinor,
    Value<String>? createdDate,
    Value<String?>? dueDate,
    Value<String?>? defaultCategoryId,
    Value<bool>? archived,
    Value<int>? revision,
    Value<int>? createdSeq,
    Value<int>? rowid,
  }) {
    return ObligationsTableCompanion(
      id: id ?? this.id,
      personId: personId ?? this.personId,
      title: title ?? this.title,
      direction: direction ?? this.direction,
      origin: origin ?? this.origin,
      originalMinor: originalMinor ?? this.originalMinor,
      remainingMinor: remainingMinor ?? this.remainingMinor,
      createdDate: createdDate ?? this.createdDate,
      dueDate: dueDate ?? this.dueDate,
      defaultCategoryId: defaultCategoryId ?? this.defaultCategoryId,
      archived: archived ?? this.archived,
      revision: revision ?? this.revision,
      createdSeq: createdSeq ?? this.createdSeq,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (personId.present) {
      map['person_id'] = Variable<String>(personId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (direction.present) {
      map['direction'] = Variable<String>(direction.value);
    }
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
    }
    if (originalMinor.present) {
      map['original_minor'] = Variable<BigInt>(originalMinor.value);
    }
    if (remainingMinor.present) {
      map['remaining_minor'] = Variable<BigInt>(remainingMinor.value);
    }
    if (createdDate.present) {
      map['created_date'] = Variable<String>(createdDate.value);
    }
    if (dueDate.present) {
      map['due_date'] = Variable<String>(dueDate.value);
    }
    if (defaultCategoryId.present) {
      map['default_category_id'] = Variable<String>(defaultCategoryId.value);
    }
    if (archived.present) {
      map['archived'] = Variable<bool>(archived.value);
    }
    if (revision.present) {
      map['revision'] = Variable<int>(revision.value);
    }
    if (createdSeq.present) {
      map['created_seq'] = Variable<int>(createdSeq.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ObligationsTableCompanion(')
          ..write('id: $id, ')
          ..write('personId: $personId, ')
          ..write('title: $title, ')
          ..write('direction: $direction, ')
          ..write('origin: $origin, ')
          ..write('originalMinor: $originalMinor, ')
          ..write('remainingMinor: $remainingMinor, ')
          ..write('createdDate: $createdDate, ')
          ..write('dueDate: $dueDate, ')
          ..write('defaultCategoryId: $defaultCategoryId, ')
          ..write('archived: $archived, ')
          ..write('revision: $revision, ')
          ..write('createdSeq: $createdSeq, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CategoriesTableTable extends CategoriesTable
    with TableInfo<$CategoriesTableTable, CategoriesTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CategoriesTableTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _iconKeyMeta = const VerificationMeta(
    'iconKey',
  );
  @override
  late final GeneratedColumn<String> iconKey = GeneratedColumn<String>(
    'icon_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _colorHexMeta = const VerificationMeta(
    'colorHex',
  );
  @override
  late final GeneratedColumn<String> colorHex = GeneratedColumn<String>(
    'color_hex',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isDefaultMeta = const VerificationMeta(
    'isDefault',
  );
  @override
  late final GeneratedColumn<bool> isDefault = GeneratedColumn<bool>(
    'is_default',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_default" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _archivedMeta = const VerificationMeta(
    'archived',
  );
  @override
  late final GeneratedColumn<bool> archived = GeneratedColumn<bool>(
    'archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("archived" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _revisionMeta = const VerificationMeta(
    'revision',
  );
  @override
  late final GeneratedColumn<int> revision = GeneratedColumn<int>(
    'revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    iconKey,
    colorHex,
    isDefault,
    archived,
    revision,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'categories_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<CategoriesTableData> instance, {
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
    if (data.containsKey('icon_key')) {
      context.handle(
        _iconKeyMeta,
        iconKey.isAcceptableOrUnknown(data['icon_key']!, _iconKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_iconKeyMeta);
    }
    if (data.containsKey('color_hex')) {
      context.handle(
        _colorHexMeta,
        colorHex.isAcceptableOrUnknown(data['color_hex']!, _colorHexMeta),
      );
    } else if (isInserting) {
      context.missing(_colorHexMeta);
    }
    if (data.containsKey('is_default')) {
      context.handle(
        _isDefaultMeta,
        isDefault.isAcceptableOrUnknown(data['is_default']!, _isDefaultMeta),
      );
    }
    if (data.containsKey('archived')) {
      context.handle(
        _archivedMeta,
        archived.isAcceptableOrUnknown(data['archived']!, _archivedMeta),
      );
    }
    if (data.containsKey('revision')) {
      context.handle(
        _revisionMeta,
        revision.isAcceptableOrUnknown(data['revision']!, _revisionMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CategoriesTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CategoriesTableData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      iconKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon_key'],
      )!,
      colorHex: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}color_hex'],
      )!,
      isDefault: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_default'],
      )!,
      archived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}archived'],
      )!,
      revision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}revision'],
      )!,
    );
  }

  @override
  $CategoriesTableTable createAlias(String alias) {
    return $CategoriesTableTable(attachedDatabase, alias);
  }
}

class CategoriesTableData extends DataClass
    implements Insertable<CategoriesTableData> {
  final String id;
  final String name;
  final String iconKey;
  final String colorHex;
  final bool isDefault;
  final bool archived;
  final int revision;
  const CategoriesTableData({
    required this.id,
    required this.name,
    required this.iconKey,
    required this.colorHex,
    required this.isDefault,
    required this.archived,
    required this.revision,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['icon_key'] = Variable<String>(iconKey);
    map['color_hex'] = Variable<String>(colorHex);
    map['is_default'] = Variable<bool>(isDefault);
    map['archived'] = Variable<bool>(archived);
    map['revision'] = Variable<int>(revision);
    return map;
  }

  CategoriesTableCompanion toCompanion(bool nullToAbsent) {
    return CategoriesTableCompanion(
      id: Value(id),
      name: Value(name),
      iconKey: Value(iconKey),
      colorHex: Value(colorHex),
      isDefault: Value(isDefault),
      archived: Value(archived),
      revision: Value(revision),
    );
  }

  factory CategoriesTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CategoriesTableData(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      iconKey: serializer.fromJson<String>(json['iconKey']),
      colorHex: serializer.fromJson<String>(json['colorHex']),
      isDefault: serializer.fromJson<bool>(json['isDefault']),
      archived: serializer.fromJson<bool>(json['archived']),
      revision: serializer.fromJson<int>(json['revision']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'iconKey': serializer.toJson<String>(iconKey),
      'colorHex': serializer.toJson<String>(colorHex),
      'isDefault': serializer.toJson<bool>(isDefault),
      'archived': serializer.toJson<bool>(archived),
      'revision': serializer.toJson<int>(revision),
    };
  }

  CategoriesTableData copyWith({
    String? id,
    String? name,
    String? iconKey,
    String? colorHex,
    bool? isDefault,
    bool? archived,
    int? revision,
  }) => CategoriesTableData(
    id: id ?? this.id,
    name: name ?? this.name,
    iconKey: iconKey ?? this.iconKey,
    colorHex: colorHex ?? this.colorHex,
    isDefault: isDefault ?? this.isDefault,
    archived: archived ?? this.archived,
    revision: revision ?? this.revision,
  );
  CategoriesTableData copyWithCompanion(CategoriesTableCompanion data) {
    return CategoriesTableData(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      iconKey: data.iconKey.present ? data.iconKey.value : this.iconKey,
      colorHex: data.colorHex.present ? data.colorHex.value : this.colorHex,
      isDefault: data.isDefault.present ? data.isDefault.value : this.isDefault,
      archived: data.archived.present ? data.archived.value : this.archived,
      revision: data.revision.present ? data.revision.value : this.revision,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CategoriesTableData(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('iconKey: $iconKey, ')
          ..write('colorHex: $colorHex, ')
          ..write('isDefault: $isDefault, ')
          ..write('archived: $archived, ')
          ..write('revision: $revision')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, name, iconKey, colorHex, isDefault, archived, revision);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CategoriesTableData &&
          other.id == this.id &&
          other.name == this.name &&
          other.iconKey == this.iconKey &&
          other.colorHex == this.colorHex &&
          other.isDefault == this.isDefault &&
          other.archived == this.archived &&
          other.revision == this.revision);
}

class CategoriesTableCompanion extends UpdateCompanion<CategoriesTableData> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> iconKey;
  final Value<String> colorHex;
  final Value<bool> isDefault;
  final Value<bool> archived;
  final Value<int> revision;
  final Value<int> rowid;
  const CategoriesTableCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.iconKey = const Value.absent(),
    this.colorHex = const Value.absent(),
    this.isDefault = const Value.absent(),
    this.archived = const Value.absent(),
    this.revision = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CategoriesTableCompanion.insert({
    required String id,
    required String name,
    required String iconKey,
    required String colorHex,
    this.isDefault = const Value.absent(),
    this.archived = const Value.absent(),
    this.revision = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       iconKey = Value(iconKey),
       colorHex = Value(colorHex);
  static Insertable<CategoriesTableData> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? iconKey,
    Expression<String>? colorHex,
    Expression<bool>? isDefault,
    Expression<bool>? archived,
    Expression<int>? revision,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (iconKey != null) 'icon_key': iconKey,
      if (colorHex != null) 'color_hex': colorHex,
      if (isDefault != null) 'is_default': isDefault,
      if (archived != null) 'archived': archived,
      if (revision != null) 'revision': revision,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CategoriesTableCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? iconKey,
    Value<String>? colorHex,
    Value<bool>? isDefault,
    Value<bool>? archived,
    Value<int>? revision,
    Value<int>? rowid,
  }) {
    return CategoriesTableCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      iconKey: iconKey ?? this.iconKey,
      colorHex: colorHex ?? this.colorHex,
      isDefault: isDefault ?? this.isDefault,
      archived: archived ?? this.archived,
      revision: revision ?? this.revision,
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
    if (iconKey.present) {
      map['icon_key'] = Variable<String>(iconKey.value);
    }
    if (colorHex.present) {
      map['color_hex'] = Variable<String>(colorHex.value);
    }
    if (isDefault.present) {
      map['is_default'] = Variable<bool>(isDefault.value);
    }
    if (archived.present) {
      map['archived'] = Variable<bool>(archived.value);
    }
    if (revision.present) {
      map['revision'] = Variable<int>(revision.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CategoriesTableCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('iconKey: $iconKey, ')
          ..write('colorHex: $colorHex, ')
          ..write('isDefault: $isDefault, ')
          ..write('archived: $archived, ')
          ..write('revision: $revision, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BudgetRulesTableTable extends BudgetRulesTable
    with TableInfo<$BudgetRulesTableTable, BudgetRulesTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BudgetRulesTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  @override
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
    'category_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _effectiveMonthMeta = const VerificationMeta(
    'effectiveMonth',
  );
  @override
  late final GeneratedColumn<String> effectiveMonth = GeneratedColumn<String>(
    'effective_month',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _limitMinorMeta = const VerificationMeta(
    'limitMinor',
  );
  @override
  late final GeneratedColumn<BigInt> limitMinor = GeneratedColumn<BigInt>(
    'limit_minor',
    aliasedName,
    false,
    type: DriftSqlType.bigInt,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isSingleMonthOverrideMeta =
      const VerificationMeta('isSingleMonthOverride');
  @override
  late final GeneratedColumn<bool> isSingleMonthOverride =
      GeneratedColumn<bool>(
        'is_single_month_override',
        aliasedName,
        false,
        type: DriftSqlType.bool,
        requiredDuringInsert: true,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("is_single_month_override" IN (0, 1))',
        ),
      );
  static const VerificationMeta _revisionMeta = const VerificationMeta(
    'revision',
  );
  @override
  late final GeneratedColumn<int> revision = GeneratedColumn<int>(
    'revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    categoryId,
    effectiveMonth,
    limitMinor,
    isSingleMonthOverride,
    revision,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'budget_rules_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<BudgetRulesTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryIdMeta);
    }
    if (data.containsKey('effective_month')) {
      context.handle(
        _effectiveMonthMeta,
        effectiveMonth.isAcceptableOrUnknown(
          data['effective_month']!,
          _effectiveMonthMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_effectiveMonthMeta);
    }
    if (data.containsKey('limit_minor')) {
      context.handle(
        _limitMinorMeta,
        limitMinor.isAcceptableOrUnknown(data['limit_minor']!, _limitMinorMeta),
      );
    } else if (isInserting) {
      context.missing(_limitMinorMeta);
    }
    if (data.containsKey('is_single_month_override')) {
      context.handle(
        _isSingleMonthOverrideMeta,
        isSingleMonthOverride.isAcceptableOrUnknown(
          data['is_single_month_override']!,
          _isSingleMonthOverrideMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_isSingleMonthOverrideMeta);
    }
    if (data.containsKey('revision')) {
      context.handle(
        _revisionMeta,
        revision.isAcceptableOrUnknown(data['revision']!, _revisionMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BudgetRulesTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BudgetRulesTableData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_id'],
      )!,
      effectiveMonth: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}effective_month'],
      )!,
      limitMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.bigInt,
        data['${effectivePrefix}limit_minor'],
      )!,
      isSingleMonthOverride: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_single_month_override'],
      )!,
      revision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}revision'],
      )!,
    );
  }

  @override
  $BudgetRulesTableTable createAlias(String alias) {
    return $BudgetRulesTableTable(attachedDatabase, alias);
  }
}

class BudgetRulesTableData extends DataClass
    implements Insertable<BudgetRulesTableData> {
  final String id;
  final String categoryId;
  final String effectiveMonth;
  final BigInt limitMinor;
  final bool isSingleMonthOverride;
  final int revision;
  const BudgetRulesTableData({
    required this.id,
    required this.categoryId,
    required this.effectiveMonth,
    required this.limitMinor,
    required this.isSingleMonthOverride,
    required this.revision,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['category_id'] = Variable<String>(categoryId);
    map['effective_month'] = Variable<String>(effectiveMonth);
    map['limit_minor'] = Variable<BigInt>(limitMinor);
    map['is_single_month_override'] = Variable<bool>(isSingleMonthOverride);
    map['revision'] = Variable<int>(revision);
    return map;
  }

  BudgetRulesTableCompanion toCompanion(bool nullToAbsent) {
    return BudgetRulesTableCompanion(
      id: Value(id),
      categoryId: Value(categoryId),
      effectiveMonth: Value(effectiveMonth),
      limitMinor: Value(limitMinor),
      isSingleMonthOverride: Value(isSingleMonthOverride),
      revision: Value(revision),
    );
  }

  factory BudgetRulesTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BudgetRulesTableData(
      id: serializer.fromJson<String>(json['id']),
      categoryId: serializer.fromJson<String>(json['categoryId']),
      effectiveMonth: serializer.fromJson<String>(json['effectiveMonth']),
      limitMinor: serializer.fromJson<BigInt>(json['limitMinor']),
      isSingleMonthOverride: serializer.fromJson<bool>(
        json['isSingleMonthOverride'],
      ),
      revision: serializer.fromJson<int>(json['revision']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'categoryId': serializer.toJson<String>(categoryId),
      'effectiveMonth': serializer.toJson<String>(effectiveMonth),
      'limitMinor': serializer.toJson<BigInt>(limitMinor),
      'isSingleMonthOverride': serializer.toJson<bool>(isSingleMonthOverride),
      'revision': serializer.toJson<int>(revision),
    };
  }

  BudgetRulesTableData copyWith({
    String? id,
    String? categoryId,
    String? effectiveMonth,
    BigInt? limitMinor,
    bool? isSingleMonthOverride,
    int? revision,
  }) => BudgetRulesTableData(
    id: id ?? this.id,
    categoryId: categoryId ?? this.categoryId,
    effectiveMonth: effectiveMonth ?? this.effectiveMonth,
    limitMinor: limitMinor ?? this.limitMinor,
    isSingleMonthOverride: isSingleMonthOverride ?? this.isSingleMonthOverride,
    revision: revision ?? this.revision,
  );
  BudgetRulesTableData copyWithCompanion(BudgetRulesTableCompanion data) {
    return BudgetRulesTableData(
      id: data.id.present ? data.id.value : this.id,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      effectiveMonth: data.effectiveMonth.present
          ? data.effectiveMonth.value
          : this.effectiveMonth,
      limitMinor: data.limitMinor.present
          ? data.limitMinor.value
          : this.limitMinor,
      isSingleMonthOverride: data.isSingleMonthOverride.present
          ? data.isSingleMonthOverride.value
          : this.isSingleMonthOverride,
      revision: data.revision.present ? data.revision.value : this.revision,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BudgetRulesTableData(')
          ..write('id: $id, ')
          ..write('categoryId: $categoryId, ')
          ..write('effectiveMonth: $effectiveMonth, ')
          ..write('limitMinor: $limitMinor, ')
          ..write('isSingleMonthOverride: $isSingleMonthOverride, ')
          ..write('revision: $revision')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    categoryId,
    effectiveMonth,
    limitMinor,
    isSingleMonthOverride,
    revision,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BudgetRulesTableData &&
          other.id == this.id &&
          other.categoryId == this.categoryId &&
          other.effectiveMonth == this.effectiveMonth &&
          other.limitMinor == this.limitMinor &&
          other.isSingleMonthOverride == this.isSingleMonthOverride &&
          other.revision == this.revision);
}

class BudgetRulesTableCompanion extends UpdateCompanion<BudgetRulesTableData> {
  final Value<String> id;
  final Value<String> categoryId;
  final Value<String> effectiveMonth;
  final Value<BigInt> limitMinor;
  final Value<bool> isSingleMonthOverride;
  final Value<int> revision;
  final Value<int> rowid;
  const BudgetRulesTableCompanion({
    this.id = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.effectiveMonth = const Value.absent(),
    this.limitMinor = const Value.absent(),
    this.isSingleMonthOverride = const Value.absent(),
    this.revision = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BudgetRulesTableCompanion.insert({
    required String id,
    required String categoryId,
    required String effectiveMonth,
    required BigInt limitMinor,
    required bool isSingleMonthOverride,
    this.revision = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       categoryId = Value(categoryId),
       effectiveMonth = Value(effectiveMonth),
       limitMinor = Value(limitMinor),
       isSingleMonthOverride = Value(isSingleMonthOverride);
  static Insertable<BudgetRulesTableData> custom({
    Expression<String>? id,
    Expression<String>? categoryId,
    Expression<String>? effectiveMonth,
    Expression<BigInt>? limitMinor,
    Expression<bool>? isSingleMonthOverride,
    Expression<int>? revision,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (categoryId != null) 'category_id': categoryId,
      if (effectiveMonth != null) 'effective_month': effectiveMonth,
      if (limitMinor != null) 'limit_minor': limitMinor,
      if (isSingleMonthOverride != null)
        'is_single_month_override': isSingleMonthOverride,
      if (revision != null) 'revision': revision,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BudgetRulesTableCompanion copyWith({
    Value<String>? id,
    Value<String>? categoryId,
    Value<String>? effectiveMonth,
    Value<BigInt>? limitMinor,
    Value<bool>? isSingleMonthOverride,
    Value<int>? revision,
    Value<int>? rowid,
  }) {
    return BudgetRulesTableCompanion(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      effectiveMonth: effectiveMonth ?? this.effectiveMonth,
      limitMinor: limitMinor ?? this.limitMinor,
      isSingleMonthOverride:
          isSingleMonthOverride ?? this.isSingleMonthOverride,
      revision: revision ?? this.revision,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (effectiveMonth.present) {
      map['effective_month'] = Variable<String>(effectiveMonth.value);
    }
    if (limitMinor.present) {
      map['limit_minor'] = Variable<BigInt>(limitMinor.value);
    }
    if (isSingleMonthOverride.present) {
      map['is_single_month_override'] = Variable<bool>(
        isSingleMonthOverride.value,
      );
    }
    if (revision.present) {
      map['revision'] = Variable<int>(revision.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BudgetRulesTableCompanion(')
          ..write('id: $id, ')
          ..write('categoryId: $categoryId, ')
          ..write('effectiveMonth: $effectiveMonth, ')
          ..write('limitMinor: $limitMinor, ')
          ..write('isSingleMonthOverride: $isSingleMonthOverride, ')
          ..write('revision: $revision, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BudgetAlertsSentTableTable extends BudgetAlertsSentTable
    with TableInfo<$BudgetAlertsSentTableTable, BudgetAlertsSentTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BudgetAlertsSentTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _dedupKeyMeta = const VerificationMeta(
    'dedupKey',
  );
  @override
  late final GeneratedColumn<String> dedupKey = GeneratedColumn<String>(
    'dedup_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  @override
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
    'category_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _monthKeyMeta = const VerificationMeta(
    'monthKey',
  );
  @override
  late final GeneratedColumn<String> monthKey = GeneratedColumn<String>(
    'month_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _levelMeta = const VerificationMeta('level');
  @override
  late final GeneratedColumn<String> level = GeneratedColumn<String>(
    'level',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [dedupKey, categoryId, monthKey, level];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'budget_alerts_sent_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<BudgetAlertsSentTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('dedup_key')) {
      context.handle(
        _dedupKeyMeta,
        dedupKey.isAcceptableOrUnknown(data['dedup_key']!, _dedupKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_dedupKeyMeta);
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryIdMeta);
    }
    if (data.containsKey('month_key')) {
      context.handle(
        _monthKeyMeta,
        monthKey.isAcceptableOrUnknown(data['month_key']!, _monthKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_monthKeyMeta);
    }
    if (data.containsKey('level')) {
      context.handle(
        _levelMeta,
        level.isAcceptableOrUnknown(data['level']!, _levelMeta),
      );
    } else if (isInserting) {
      context.missing(_levelMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {dedupKey};
  @override
  BudgetAlertsSentTableData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BudgetAlertsSentTableData(
      dedupKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dedup_key'],
      )!,
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_id'],
      )!,
      monthKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}month_key'],
      )!,
      level: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}level'],
      )!,
    );
  }

  @override
  $BudgetAlertsSentTableTable createAlias(String alias) {
    return $BudgetAlertsSentTableTable(attachedDatabase, alias);
  }
}

class BudgetAlertsSentTableData extends DataClass
    implements Insertable<BudgetAlertsSentTableData> {
  final String dedupKey;
  final String categoryId;
  final String monthKey;
  final String level;
  const BudgetAlertsSentTableData({
    required this.dedupKey,
    required this.categoryId,
    required this.monthKey,
    required this.level,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['dedup_key'] = Variable<String>(dedupKey);
    map['category_id'] = Variable<String>(categoryId);
    map['month_key'] = Variable<String>(monthKey);
    map['level'] = Variable<String>(level);
    return map;
  }

  BudgetAlertsSentTableCompanion toCompanion(bool nullToAbsent) {
    return BudgetAlertsSentTableCompanion(
      dedupKey: Value(dedupKey),
      categoryId: Value(categoryId),
      monthKey: Value(monthKey),
      level: Value(level),
    );
  }

  factory BudgetAlertsSentTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BudgetAlertsSentTableData(
      dedupKey: serializer.fromJson<String>(json['dedupKey']),
      categoryId: serializer.fromJson<String>(json['categoryId']),
      monthKey: serializer.fromJson<String>(json['monthKey']),
      level: serializer.fromJson<String>(json['level']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'dedupKey': serializer.toJson<String>(dedupKey),
      'categoryId': serializer.toJson<String>(categoryId),
      'monthKey': serializer.toJson<String>(monthKey),
      'level': serializer.toJson<String>(level),
    };
  }

  BudgetAlertsSentTableData copyWith({
    String? dedupKey,
    String? categoryId,
    String? monthKey,
    String? level,
  }) => BudgetAlertsSentTableData(
    dedupKey: dedupKey ?? this.dedupKey,
    categoryId: categoryId ?? this.categoryId,
    monthKey: monthKey ?? this.monthKey,
    level: level ?? this.level,
  );
  BudgetAlertsSentTableData copyWithCompanion(
    BudgetAlertsSentTableCompanion data,
  ) {
    return BudgetAlertsSentTableData(
      dedupKey: data.dedupKey.present ? data.dedupKey.value : this.dedupKey,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      monthKey: data.monthKey.present ? data.monthKey.value : this.monthKey,
      level: data.level.present ? data.level.value : this.level,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BudgetAlertsSentTableData(')
          ..write('dedupKey: $dedupKey, ')
          ..write('categoryId: $categoryId, ')
          ..write('monthKey: $monthKey, ')
          ..write('level: $level')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(dedupKey, categoryId, monthKey, level);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BudgetAlertsSentTableData &&
          other.dedupKey == this.dedupKey &&
          other.categoryId == this.categoryId &&
          other.monthKey == this.monthKey &&
          other.level == this.level);
}

class BudgetAlertsSentTableCompanion
    extends UpdateCompanion<BudgetAlertsSentTableData> {
  final Value<String> dedupKey;
  final Value<String> categoryId;
  final Value<String> monthKey;
  final Value<String> level;
  final Value<int> rowid;
  const BudgetAlertsSentTableCompanion({
    this.dedupKey = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.monthKey = const Value.absent(),
    this.level = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BudgetAlertsSentTableCompanion.insert({
    required String dedupKey,
    required String categoryId,
    required String monthKey,
    required String level,
    this.rowid = const Value.absent(),
  }) : dedupKey = Value(dedupKey),
       categoryId = Value(categoryId),
       monthKey = Value(monthKey),
       level = Value(level);
  static Insertable<BudgetAlertsSentTableData> custom({
    Expression<String>? dedupKey,
    Expression<String>? categoryId,
    Expression<String>? monthKey,
    Expression<String>? level,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (dedupKey != null) 'dedup_key': dedupKey,
      if (categoryId != null) 'category_id': categoryId,
      if (monthKey != null) 'month_key': monthKey,
      if (level != null) 'level': level,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BudgetAlertsSentTableCompanion copyWith({
    Value<String>? dedupKey,
    Value<String>? categoryId,
    Value<String>? monthKey,
    Value<String>? level,
    Value<int>? rowid,
  }) {
    return BudgetAlertsSentTableCompanion(
      dedupKey: dedupKey ?? this.dedupKey,
      categoryId: categoryId ?? this.categoryId,
      monthKey: monthKey ?? this.monthKey,
      level: level ?? this.level,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (dedupKey.present) {
      map['dedup_key'] = Variable<String>(dedupKey.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (monthKey.present) {
      map['month_key'] = Variable<String>(monthKey.value);
    }
    if (level.present) {
      map['level'] = Variable<String>(level.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BudgetAlertsSentTableCompanion(')
          ..write('dedupKey: $dedupKey, ')
          ..write('categoryId: $categoryId, ')
          ..write('monthKey: $monthKey, ')
          ..write('level: $level, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LedgerEntriesTableTable extends LedgerEntriesTable
    with TableInfo<$LedgerEntriesTableTable, LedgerEntriesTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LedgerEntriesTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _opIdMeta = const VerificationMeta('opId');
  @override
  late final GeneratedColumn<String> opId = GeneratedColumn<String>(
    'op_id',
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
  static const VerificationMeta _effectiveDateMeta = const VerificationMeta(
    'effectiveDate',
  );
  @override
  late final GeneratedColumn<String> effectiveDate = GeneratedColumn<String>(
    'effective_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _amountMinorMeta = const VerificationMeta(
    'amountMinor',
  );
  @override
  late final GeneratedColumn<BigInt> amountMinor = GeneratedColumn<BigInt>(
    'amount_minor',
    aliasedName,
    false,
    type: DriftSqlType.bigInt,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accountIdMeta = const VerificationMeta(
    'accountId',
  );
  @override
  late final GeneratedColumn<String> accountId = GeneratedColumn<String>(
    'account_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _counterAccountIdMeta = const VerificationMeta(
    'counterAccountId',
  );
  @override
  late final GeneratedColumn<String> counterAccountId = GeneratedColumn<String>(
    'counter_account_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _personIdMeta = const VerificationMeta(
    'personId',
  );
  @override
  late final GeneratedColumn<String> personId = GeneratedColumn<String>(
    'person_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  @override
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
    'category_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _obligationIdMeta = const VerificationMeta(
    'obligationId',
  );
  @override
  late final GeneratedColumn<String> obligationId = GeneratedColumn<String>(
    'obligation_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _excessObligationIdMeta =
      const VerificationMeta('excessObligationId');
  @override
  late final GeneratedColumn<String> excessObligationId =
      GeneratedColumn<String>(
        'excess_obligation_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _allocationsJsonMeta = const VerificationMeta(
    'allocationsJson',
  );
  @override
  late final GeneratedColumn<String> allocationsJson = GeneratedColumn<String>(
    'allocations_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _ownCostMinorMeta = const VerificationMeta(
    'ownCostMinor',
  );
  @override
  late final GeneratedColumn<BigInt> ownCostMinor = GeneratedColumn<BigInt>(
    'own_cost_minor',
    aliasedName,
    true,
    type: DriftSqlType.bigInt,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _recoverableMinorMeta = const VerificationMeta(
    'recoverableMinor',
  );
  @override
  late final GeneratedColumn<BigInt> recoverableMinor = GeneratedColumn<BigInt>(
    'recoverable_minor',
    aliasedName,
    true,
    type: DriftSqlType.bigInt,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _netWorthDeltaMinorMeta =
      const VerificationMeta('netWorthDeltaMinor');
  @override
  late final GeneratedColumn<BigInt> netWorthDeltaMinor =
      GeneratedColumn<BigInt>(
        'net_worth_delta_minor',
        aliasedName,
        true,
        type: DriftSqlType.bigInt,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _reversedEntryIdMeta = const VerificationMeta(
    'reversedEntryId',
  );
  @override
  late final GeneratedColumn<String> reversedEntryId = GeneratedColumn<String>(
    'reversed_entry_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isReversedMeta = const VerificationMeta(
    'isReversed',
  );
  @override
  late final GeneratedColumn<bool> isReversed = GeneratedColumn<bool>(
    'is_reversed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_reversed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _syncStatusMeta = const VerificationMeta(
    'syncStatus',
  );
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
    'sync_status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('localCommitted'),
  );
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
    'seq',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    opId,
    kind,
    effectiveDate,
    amountMinor,
    accountId,
    counterAccountId,
    personId,
    categoryId,
    obligationId,
    excessObligationId,
    allocationsJson,
    ownCostMinor,
    recoverableMinor,
    netWorthDeltaMinor,
    note,
    reversedEntryId,
    isReversed,
    syncStatus,
    seq,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ledger_entries_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<LedgerEntriesTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('op_id')) {
      context.handle(
        _opIdMeta,
        opId.isAcceptableOrUnknown(data['op_id']!, _opIdMeta),
      );
    } else if (isInserting) {
      context.missing(_opIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('effective_date')) {
      context.handle(
        _effectiveDateMeta,
        effectiveDate.isAcceptableOrUnknown(
          data['effective_date']!,
          _effectiveDateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_effectiveDateMeta);
    }
    if (data.containsKey('amount_minor')) {
      context.handle(
        _amountMinorMeta,
        amountMinor.isAcceptableOrUnknown(
          data['amount_minor']!,
          _amountMinorMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_amountMinorMeta);
    }
    if (data.containsKey('account_id')) {
      context.handle(
        _accountIdMeta,
        accountId.isAcceptableOrUnknown(data['account_id']!, _accountIdMeta),
      );
    }
    if (data.containsKey('counter_account_id')) {
      context.handle(
        _counterAccountIdMeta,
        counterAccountId.isAcceptableOrUnknown(
          data['counter_account_id']!,
          _counterAccountIdMeta,
        ),
      );
    }
    if (data.containsKey('person_id')) {
      context.handle(
        _personIdMeta,
        personId.isAcceptableOrUnknown(data['person_id']!, _personIdMeta),
      );
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
    }
    if (data.containsKey('obligation_id')) {
      context.handle(
        _obligationIdMeta,
        obligationId.isAcceptableOrUnknown(
          data['obligation_id']!,
          _obligationIdMeta,
        ),
      );
    }
    if (data.containsKey('excess_obligation_id')) {
      context.handle(
        _excessObligationIdMeta,
        excessObligationId.isAcceptableOrUnknown(
          data['excess_obligation_id']!,
          _excessObligationIdMeta,
        ),
      );
    }
    if (data.containsKey('allocations_json')) {
      context.handle(
        _allocationsJsonMeta,
        allocationsJson.isAcceptableOrUnknown(
          data['allocations_json']!,
          _allocationsJsonMeta,
        ),
      );
    }
    if (data.containsKey('own_cost_minor')) {
      context.handle(
        _ownCostMinorMeta,
        ownCostMinor.isAcceptableOrUnknown(
          data['own_cost_minor']!,
          _ownCostMinorMeta,
        ),
      );
    }
    if (data.containsKey('recoverable_minor')) {
      context.handle(
        _recoverableMinorMeta,
        recoverableMinor.isAcceptableOrUnknown(
          data['recoverable_minor']!,
          _recoverableMinorMeta,
        ),
      );
    }
    if (data.containsKey('net_worth_delta_minor')) {
      context.handle(
        _netWorthDeltaMinorMeta,
        netWorthDeltaMinor.isAcceptableOrUnknown(
          data['net_worth_delta_minor']!,
          _netWorthDeltaMinorMeta,
        ),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('reversed_entry_id')) {
      context.handle(
        _reversedEntryIdMeta,
        reversedEntryId.isAcceptableOrUnknown(
          data['reversed_entry_id']!,
          _reversedEntryIdMeta,
        ),
      );
    }
    if (data.containsKey('is_reversed')) {
      context.handle(
        _isReversedMeta,
        isReversed.isAcceptableOrUnknown(data['is_reversed']!, _isReversedMeta),
      );
    }
    if (data.containsKey('sync_status')) {
      context.handle(
        _syncStatusMeta,
        syncStatus.isAcceptableOrUnknown(data['sync_status']!, _syncStatusMeta),
      );
    }
    if (data.containsKey('seq')) {
      context.handle(
        _seqMeta,
        seq.isAcceptableOrUnknown(data['seq']!, _seqMeta),
      );
    } else if (isInserting) {
      context.missing(_seqMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LedgerEntriesTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LedgerEntriesTableData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      opId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}op_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      effectiveDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}effective_date'],
      )!,
      amountMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.bigInt,
        data['${effectivePrefix}amount_minor'],
      )!,
      accountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_id'],
      ),
      counterAccountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}counter_account_id'],
      ),
      personId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}person_id'],
      ),
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_id'],
      ),
      obligationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}obligation_id'],
      ),
      excessObligationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}excess_obligation_id'],
      ),
      allocationsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}allocations_json'],
      )!,
      ownCostMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.bigInt,
        data['${effectivePrefix}own_cost_minor'],
      ),
      recoverableMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.bigInt,
        data['${effectivePrefix}recoverable_minor'],
      ),
      netWorthDeltaMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.bigInt,
        data['${effectivePrefix}net_worth_delta_minor'],
      ),
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      )!,
      reversedEntryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reversed_entry_id'],
      ),
      isReversed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_reversed'],
      )!,
      syncStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_status'],
      )!,
      seq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seq'],
      )!,
    );
  }

  @override
  $LedgerEntriesTableTable createAlias(String alias) {
    return $LedgerEntriesTableTable(attachedDatabase, alias);
  }
}

class LedgerEntriesTableData extends DataClass
    implements Insertable<LedgerEntriesTableData> {
  final String id;
  final String opId;
  final String kind;
  final String effectiveDate;
  final BigInt amountMinor;
  final String? accountId;
  final String? counterAccountId;
  final String? personId;
  final String? categoryId;
  final String? obligationId;
  final String? excessObligationId;
  final String allocationsJson;
  final BigInt? ownCostMinor;
  final BigInt? recoverableMinor;
  final BigInt? netWorthDeltaMinor;
  final String note;
  final String? reversedEntryId;
  final bool isReversed;
  final String syncStatus;
  final int seq;
  const LedgerEntriesTableData({
    required this.id,
    required this.opId,
    required this.kind,
    required this.effectiveDate,
    required this.amountMinor,
    this.accountId,
    this.counterAccountId,
    this.personId,
    this.categoryId,
    this.obligationId,
    this.excessObligationId,
    required this.allocationsJson,
    this.ownCostMinor,
    this.recoverableMinor,
    this.netWorthDeltaMinor,
    required this.note,
    this.reversedEntryId,
    required this.isReversed,
    required this.syncStatus,
    required this.seq,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['op_id'] = Variable<String>(opId);
    map['kind'] = Variable<String>(kind);
    map['effective_date'] = Variable<String>(effectiveDate);
    map['amount_minor'] = Variable<BigInt>(amountMinor);
    if (!nullToAbsent || accountId != null) {
      map['account_id'] = Variable<String>(accountId);
    }
    if (!nullToAbsent || counterAccountId != null) {
      map['counter_account_id'] = Variable<String>(counterAccountId);
    }
    if (!nullToAbsent || personId != null) {
      map['person_id'] = Variable<String>(personId);
    }
    if (!nullToAbsent || categoryId != null) {
      map['category_id'] = Variable<String>(categoryId);
    }
    if (!nullToAbsent || obligationId != null) {
      map['obligation_id'] = Variable<String>(obligationId);
    }
    if (!nullToAbsent || excessObligationId != null) {
      map['excess_obligation_id'] = Variable<String>(excessObligationId);
    }
    map['allocations_json'] = Variable<String>(allocationsJson);
    if (!nullToAbsent || ownCostMinor != null) {
      map['own_cost_minor'] = Variable<BigInt>(ownCostMinor);
    }
    if (!nullToAbsent || recoverableMinor != null) {
      map['recoverable_minor'] = Variable<BigInt>(recoverableMinor);
    }
    if (!nullToAbsent || netWorthDeltaMinor != null) {
      map['net_worth_delta_minor'] = Variable<BigInt>(netWorthDeltaMinor);
    }
    map['note'] = Variable<String>(note);
    if (!nullToAbsent || reversedEntryId != null) {
      map['reversed_entry_id'] = Variable<String>(reversedEntryId);
    }
    map['is_reversed'] = Variable<bool>(isReversed);
    map['sync_status'] = Variable<String>(syncStatus);
    map['seq'] = Variable<int>(seq);
    return map;
  }

  LedgerEntriesTableCompanion toCompanion(bool nullToAbsent) {
    return LedgerEntriesTableCompanion(
      id: Value(id),
      opId: Value(opId),
      kind: Value(kind),
      effectiveDate: Value(effectiveDate),
      amountMinor: Value(amountMinor),
      accountId: accountId == null && nullToAbsent
          ? const Value.absent()
          : Value(accountId),
      counterAccountId: counterAccountId == null && nullToAbsent
          ? const Value.absent()
          : Value(counterAccountId),
      personId: personId == null && nullToAbsent
          ? const Value.absent()
          : Value(personId),
      categoryId: categoryId == null && nullToAbsent
          ? const Value.absent()
          : Value(categoryId),
      obligationId: obligationId == null && nullToAbsent
          ? const Value.absent()
          : Value(obligationId),
      excessObligationId: excessObligationId == null && nullToAbsent
          ? const Value.absent()
          : Value(excessObligationId),
      allocationsJson: Value(allocationsJson),
      ownCostMinor: ownCostMinor == null && nullToAbsent
          ? const Value.absent()
          : Value(ownCostMinor),
      recoverableMinor: recoverableMinor == null && nullToAbsent
          ? const Value.absent()
          : Value(recoverableMinor),
      netWorthDeltaMinor: netWorthDeltaMinor == null && nullToAbsent
          ? const Value.absent()
          : Value(netWorthDeltaMinor),
      note: Value(note),
      reversedEntryId: reversedEntryId == null && nullToAbsent
          ? const Value.absent()
          : Value(reversedEntryId),
      isReversed: Value(isReversed),
      syncStatus: Value(syncStatus),
      seq: Value(seq),
    );
  }

  factory LedgerEntriesTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LedgerEntriesTableData(
      id: serializer.fromJson<String>(json['id']),
      opId: serializer.fromJson<String>(json['opId']),
      kind: serializer.fromJson<String>(json['kind']),
      effectiveDate: serializer.fromJson<String>(json['effectiveDate']),
      amountMinor: serializer.fromJson<BigInt>(json['amountMinor']),
      accountId: serializer.fromJson<String?>(json['accountId']),
      counterAccountId: serializer.fromJson<String?>(json['counterAccountId']),
      personId: serializer.fromJson<String?>(json['personId']),
      categoryId: serializer.fromJson<String?>(json['categoryId']),
      obligationId: serializer.fromJson<String?>(json['obligationId']),
      excessObligationId: serializer.fromJson<String?>(
        json['excessObligationId'],
      ),
      allocationsJson: serializer.fromJson<String>(json['allocationsJson']),
      ownCostMinor: serializer.fromJson<BigInt?>(json['ownCostMinor']),
      recoverableMinor: serializer.fromJson<BigInt?>(json['recoverableMinor']),
      netWorthDeltaMinor: serializer.fromJson<BigInt?>(
        json['netWorthDeltaMinor'],
      ),
      note: serializer.fromJson<String>(json['note']),
      reversedEntryId: serializer.fromJson<String?>(json['reversedEntryId']),
      isReversed: serializer.fromJson<bool>(json['isReversed']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      seq: serializer.fromJson<int>(json['seq']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'opId': serializer.toJson<String>(opId),
      'kind': serializer.toJson<String>(kind),
      'effectiveDate': serializer.toJson<String>(effectiveDate),
      'amountMinor': serializer.toJson<BigInt>(amountMinor),
      'accountId': serializer.toJson<String?>(accountId),
      'counterAccountId': serializer.toJson<String?>(counterAccountId),
      'personId': serializer.toJson<String?>(personId),
      'categoryId': serializer.toJson<String?>(categoryId),
      'obligationId': serializer.toJson<String?>(obligationId),
      'excessObligationId': serializer.toJson<String?>(excessObligationId),
      'allocationsJson': serializer.toJson<String>(allocationsJson),
      'ownCostMinor': serializer.toJson<BigInt?>(ownCostMinor),
      'recoverableMinor': serializer.toJson<BigInt?>(recoverableMinor),
      'netWorthDeltaMinor': serializer.toJson<BigInt?>(netWorthDeltaMinor),
      'note': serializer.toJson<String>(note),
      'reversedEntryId': serializer.toJson<String?>(reversedEntryId),
      'isReversed': serializer.toJson<bool>(isReversed),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'seq': serializer.toJson<int>(seq),
    };
  }

  LedgerEntriesTableData copyWith({
    String? id,
    String? opId,
    String? kind,
    String? effectiveDate,
    BigInt? amountMinor,
    Value<String?> accountId = const Value.absent(),
    Value<String?> counterAccountId = const Value.absent(),
    Value<String?> personId = const Value.absent(),
    Value<String?> categoryId = const Value.absent(),
    Value<String?> obligationId = const Value.absent(),
    Value<String?> excessObligationId = const Value.absent(),
    String? allocationsJson,
    Value<BigInt?> ownCostMinor = const Value.absent(),
    Value<BigInt?> recoverableMinor = const Value.absent(),
    Value<BigInt?> netWorthDeltaMinor = const Value.absent(),
    String? note,
    Value<String?> reversedEntryId = const Value.absent(),
    bool? isReversed,
    String? syncStatus,
    int? seq,
  }) => LedgerEntriesTableData(
    id: id ?? this.id,
    opId: opId ?? this.opId,
    kind: kind ?? this.kind,
    effectiveDate: effectiveDate ?? this.effectiveDate,
    amountMinor: amountMinor ?? this.amountMinor,
    accountId: accountId.present ? accountId.value : this.accountId,
    counterAccountId: counterAccountId.present
        ? counterAccountId.value
        : this.counterAccountId,
    personId: personId.present ? personId.value : this.personId,
    categoryId: categoryId.present ? categoryId.value : this.categoryId,
    obligationId: obligationId.present ? obligationId.value : this.obligationId,
    excessObligationId: excessObligationId.present
        ? excessObligationId.value
        : this.excessObligationId,
    allocationsJson: allocationsJson ?? this.allocationsJson,
    ownCostMinor: ownCostMinor.present ? ownCostMinor.value : this.ownCostMinor,
    recoverableMinor: recoverableMinor.present
        ? recoverableMinor.value
        : this.recoverableMinor,
    netWorthDeltaMinor: netWorthDeltaMinor.present
        ? netWorthDeltaMinor.value
        : this.netWorthDeltaMinor,
    note: note ?? this.note,
    reversedEntryId: reversedEntryId.present
        ? reversedEntryId.value
        : this.reversedEntryId,
    isReversed: isReversed ?? this.isReversed,
    syncStatus: syncStatus ?? this.syncStatus,
    seq: seq ?? this.seq,
  );
  LedgerEntriesTableData copyWithCompanion(LedgerEntriesTableCompanion data) {
    return LedgerEntriesTableData(
      id: data.id.present ? data.id.value : this.id,
      opId: data.opId.present ? data.opId.value : this.opId,
      kind: data.kind.present ? data.kind.value : this.kind,
      effectiveDate: data.effectiveDate.present
          ? data.effectiveDate.value
          : this.effectiveDate,
      amountMinor: data.amountMinor.present
          ? data.amountMinor.value
          : this.amountMinor,
      accountId: data.accountId.present ? data.accountId.value : this.accountId,
      counterAccountId: data.counterAccountId.present
          ? data.counterAccountId.value
          : this.counterAccountId,
      personId: data.personId.present ? data.personId.value : this.personId,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      obligationId: data.obligationId.present
          ? data.obligationId.value
          : this.obligationId,
      excessObligationId: data.excessObligationId.present
          ? data.excessObligationId.value
          : this.excessObligationId,
      allocationsJson: data.allocationsJson.present
          ? data.allocationsJson.value
          : this.allocationsJson,
      ownCostMinor: data.ownCostMinor.present
          ? data.ownCostMinor.value
          : this.ownCostMinor,
      recoverableMinor: data.recoverableMinor.present
          ? data.recoverableMinor.value
          : this.recoverableMinor,
      netWorthDeltaMinor: data.netWorthDeltaMinor.present
          ? data.netWorthDeltaMinor.value
          : this.netWorthDeltaMinor,
      note: data.note.present ? data.note.value : this.note,
      reversedEntryId: data.reversedEntryId.present
          ? data.reversedEntryId.value
          : this.reversedEntryId,
      isReversed: data.isReversed.present
          ? data.isReversed.value
          : this.isReversed,
      syncStatus: data.syncStatus.present
          ? data.syncStatus.value
          : this.syncStatus,
      seq: data.seq.present ? data.seq.value : this.seq,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LedgerEntriesTableData(')
          ..write('id: $id, ')
          ..write('opId: $opId, ')
          ..write('kind: $kind, ')
          ..write('effectiveDate: $effectiveDate, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('accountId: $accountId, ')
          ..write('counterAccountId: $counterAccountId, ')
          ..write('personId: $personId, ')
          ..write('categoryId: $categoryId, ')
          ..write('obligationId: $obligationId, ')
          ..write('excessObligationId: $excessObligationId, ')
          ..write('allocationsJson: $allocationsJson, ')
          ..write('ownCostMinor: $ownCostMinor, ')
          ..write('recoverableMinor: $recoverableMinor, ')
          ..write('netWorthDeltaMinor: $netWorthDeltaMinor, ')
          ..write('note: $note, ')
          ..write('reversedEntryId: $reversedEntryId, ')
          ..write('isReversed: $isReversed, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('seq: $seq')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    opId,
    kind,
    effectiveDate,
    amountMinor,
    accountId,
    counterAccountId,
    personId,
    categoryId,
    obligationId,
    excessObligationId,
    allocationsJson,
    ownCostMinor,
    recoverableMinor,
    netWorthDeltaMinor,
    note,
    reversedEntryId,
    isReversed,
    syncStatus,
    seq,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LedgerEntriesTableData &&
          other.id == this.id &&
          other.opId == this.opId &&
          other.kind == this.kind &&
          other.effectiveDate == this.effectiveDate &&
          other.amountMinor == this.amountMinor &&
          other.accountId == this.accountId &&
          other.counterAccountId == this.counterAccountId &&
          other.personId == this.personId &&
          other.categoryId == this.categoryId &&
          other.obligationId == this.obligationId &&
          other.excessObligationId == this.excessObligationId &&
          other.allocationsJson == this.allocationsJson &&
          other.ownCostMinor == this.ownCostMinor &&
          other.recoverableMinor == this.recoverableMinor &&
          other.netWorthDeltaMinor == this.netWorthDeltaMinor &&
          other.note == this.note &&
          other.reversedEntryId == this.reversedEntryId &&
          other.isReversed == this.isReversed &&
          other.syncStatus == this.syncStatus &&
          other.seq == this.seq);
}

class LedgerEntriesTableCompanion
    extends UpdateCompanion<LedgerEntriesTableData> {
  final Value<String> id;
  final Value<String> opId;
  final Value<String> kind;
  final Value<String> effectiveDate;
  final Value<BigInt> amountMinor;
  final Value<String?> accountId;
  final Value<String?> counterAccountId;
  final Value<String?> personId;
  final Value<String?> categoryId;
  final Value<String?> obligationId;
  final Value<String?> excessObligationId;
  final Value<String> allocationsJson;
  final Value<BigInt?> ownCostMinor;
  final Value<BigInt?> recoverableMinor;
  final Value<BigInt?> netWorthDeltaMinor;
  final Value<String> note;
  final Value<String?> reversedEntryId;
  final Value<bool> isReversed;
  final Value<String> syncStatus;
  final Value<int> seq;
  final Value<int> rowid;
  const LedgerEntriesTableCompanion({
    this.id = const Value.absent(),
    this.opId = const Value.absent(),
    this.kind = const Value.absent(),
    this.effectiveDate = const Value.absent(),
    this.amountMinor = const Value.absent(),
    this.accountId = const Value.absent(),
    this.counterAccountId = const Value.absent(),
    this.personId = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.obligationId = const Value.absent(),
    this.excessObligationId = const Value.absent(),
    this.allocationsJson = const Value.absent(),
    this.ownCostMinor = const Value.absent(),
    this.recoverableMinor = const Value.absent(),
    this.netWorthDeltaMinor = const Value.absent(),
    this.note = const Value.absent(),
    this.reversedEntryId = const Value.absent(),
    this.isReversed = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.seq = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LedgerEntriesTableCompanion.insert({
    required String id,
    required String opId,
    required String kind,
    required String effectiveDate,
    required BigInt amountMinor,
    this.accountId = const Value.absent(),
    this.counterAccountId = const Value.absent(),
    this.personId = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.obligationId = const Value.absent(),
    this.excessObligationId = const Value.absent(),
    this.allocationsJson = const Value.absent(),
    this.ownCostMinor = const Value.absent(),
    this.recoverableMinor = const Value.absent(),
    this.netWorthDeltaMinor = const Value.absent(),
    this.note = const Value.absent(),
    this.reversedEntryId = const Value.absent(),
    this.isReversed = const Value.absent(),
    this.syncStatus = const Value.absent(),
    required int seq,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       opId = Value(opId),
       kind = Value(kind),
       effectiveDate = Value(effectiveDate),
       amountMinor = Value(amountMinor),
       seq = Value(seq);
  static Insertable<LedgerEntriesTableData> custom({
    Expression<String>? id,
    Expression<String>? opId,
    Expression<String>? kind,
    Expression<String>? effectiveDate,
    Expression<BigInt>? amountMinor,
    Expression<String>? accountId,
    Expression<String>? counterAccountId,
    Expression<String>? personId,
    Expression<String>? categoryId,
    Expression<String>? obligationId,
    Expression<String>? excessObligationId,
    Expression<String>? allocationsJson,
    Expression<BigInt>? ownCostMinor,
    Expression<BigInt>? recoverableMinor,
    Expression<BigInt>? netWorthDeltaMinor,
    Expression<String>? note,
    Expression<String>? reversedEntryId,
    Expression<bool>? isReversed,
    Expression<String>? syncStatus,
    Expression<int>? seq,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (opId != null) 'op_id': opId,
      if (kind != null) 'kind': kind,
      if (effectiveDate != null) 'effective_date': effectiveDate,
      if (amountMinor != null) 'amount_minor': amountMinor,
      if (accountId != null) 'account_id': accountId,
      if (counterAccountId != null) 'counter_account_id': counterAccountId,
      if (personId != null) 'person_id': personId,
      if (categoryId != null) 'category_id': categoryId,
      if (obligationId != null) 'obligation_id': obligationId,
      if (excessObligationId != null)
        'excess_obligation_id': excessObligationId,
      if (allocationsJson != null) 'allocations_json': allocationsJson,
      if (ownCostMinor != null) 'own_cost_minor': ownCostMinor,
      if (recoverableMinor != null) 'recoverable_minor': recoverableMinor,
      if (netWorthDeltaMinor != null)
        'net_worth_delta_minor': netWorthDeltaMinor,
      if (note != null) 'note': note,
      if (reversedEntryId != null) 'reversed_entry_id': reversedEntryId,
      if (isReversed != null) 'is_reversed': isReversed,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (seq != null) 'seq': seq,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LedgerEntriesTableCompanion copyWith({
    Value<String>? id,
    Value<String>? opId,
    Value<String>? kind,
    Value<String>? effectiveDate,
    Value<BigInt>? amountMinor,
    Value<String?>? accountId,
    Value<String?>? counterAccountId,
    Value<String?>? personId,
    Value<String?>? categoryId,
    Value<String?>? obligationId,
    Value<String?>? excessObligationId,
    Value<String>? allocationsJson,
    Value<BigInt?>? ownCostMinor,
    Value<BigInt?>? recoverableMinor,
    Value<BigInt?>? netWorthDeltaMinor,
    Value<String>? note,
    Value<String?>? reversedEntryId,
    Value<bool>? isReversed,
    Value<String>? syncStatus,
    Value<int>? seq,
    Value<int>? rowid,
  }) {
    return LedgerEntriesTableCompanion(
      id: id ?? this.id,
      opId: opId ?? this.opId,
      kind: kind ?? this.kind,
      effectiveDate: effectiveDate ?? this.effectiveDate,
      amountMinor: amountMinor ?? this.amountMinor,
      accountId: accountId ?? this.accountId,
      counterAccountId: counterAccountId ?? this.counterAccountId,
      personId: personId ?? this.personId,
      categoryId: categoryId ?? this.categoryId,
      obligationId: obligationId ?? this.obligationId,
      excessObligationId: excessObligationId ?? this.excessObligationId,
      allocationsJson: allocationsJson ?? this.allocationsJson,
      ownCostMinor: ownCostMinor ?? this.ownCostMinor,
      recoverableMinor: recoverableMinor ?? this.recoverableMinor,
      netWorthDeltaMinor: netWorthDeltaMinor ?? this.netWorthDeltaMinor,
      note: note ?? this.note,
      reversedEntryId: reversedEntryId ?? this.reversedEntryId,
      isReversed: isReversed ?? this.isReversed,
      syncStatus: syncStatus ?? this.syncStatus,
      seq: seq ?? this.seq,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (opId.present) {
      map['op_id'] = Variable<String>(opId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (effectiveDate.present) {
      map['effective_date'] = Variable<String>(effectiveDate.value);
    }
    if (amountMinor.present) {
      map['amount_minor'] = Variable<BigInt>(amountMinor.value);
    }
    if (accountId.present) {
      map['account_id'] = Variable<String>(accountId.value);
    }
    if (counterAccountId.present) {
      map['counter_account_id'] = Variable<String>(counterAccountId.value);
    }
    if (personId.present) {
      map['person_id'] = Variable<String>(personId.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (obligationId.present) {
      map['obligation_id'] = Variable<String>(obligationId.value);
    }
    if (excessObligationId.present) {
      map['excess_obligation_id'] = Variable<String>(excessObligationId.value);
    }
    if (allocationsJson.present) {
      map['allocations_json'] = Variable<String>(allocationsJson.value);
    }
    if (ownCostMinor.present) {
      map['own_cost_minor'] = Variable<BigInt>(ownCostMinor.value);
    }
    if (recoverableMinor.present) {
      map['recoverable_minor'] = Variable<BigInt>(recoverableMinor.value);
    }
    if (netWorthDeltaMinor.present) {
      map['net_worth_delta_minor'] = Variable<BigInt>(netWorthDeltaMinor.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (reversedEntryId.present) {
      map['reversed_entry_id'] = Variable<String>(reversedEntryId.value);
    }
    if (isReversed.present) {
      map['is_reversed'] = Variable<bool>(isReversed.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LedgerEntriesTableCompanion(')
          ..write('id: $id, ')
          ..write('opId: $opId, ')
          ..write('kind: $kind, ')
          ..write('effectiveDate: $effectiveDate, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('accountId: $accountId, ')
          ..write('counterAccountId: $counterAccountId, ')
          ..write('personId: $personId, ')
          ..write('categoryId: $categoryId, ')
          ..write('obligationId: $obligationId, ')
          ..write('excessObligationId: $excessObligationId, ')
          ..write('allocationsJson: $allocationsJson, ')
          ..write('ownCostMinor: $ownCostMinor, ')
          ..write('recoverableMinor: $recoverableMinor, ')
          ..write('netWorthDeltaMinor: $netWorthDeltaMinor, ')
          ..write('note: $note, ')
          ..write('reversedEntryId: $reversedEntryId, ')
          ..write('isReversed: $isReversed, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('seq: $seq, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $OutboxTableTable extends OutboxTable
    with TableInfo<$OutboxTableTable, OutboxTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OutboxTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _opIdMeta = const VerificationMeta('opId');
  @override
  late final GeneratedColumn<String> opId = GeneratedColumn<String>(
    'op_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _commandKindMeta = const VerificationMeta(
    'commandKind',
  );
  @override
  late final GeneratedColumn<String> commandKind = GeneratedColumn<String>(
    'command_kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  static const VerificationMeta _payloadHashMeta = const VerificationMeta(
    'payloadHash',
  );
  @override
  late final GeneratedColumn<String> payloadHash = GeneratedColumn<String>(
    'payload_hash',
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
    requiredDuringInsert: false,
    defaultValue: const Constant('pending'),
  );
  static const VerificationMeta _attemptCountMeta = const VerificationMeta(
    'attemptCount',
  );
  @override
  late final GeneratedColumn<int> attemptCount = GeneratedColumn<int>(
    'attempt_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastErrorMeta = const VerificationMeta(
    'lastError',
  );
  @override
  late final GeneratedColumn<String> lastError = GeneratedColumn<String>(
    'last_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<BigInt> createdAtMs = GeneratedColumn<BigInt>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.bigInt,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<BigInt> updatedAtMs = GeneratedColumn<BigInt>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.bigInt,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    opId,
    commandKind,
    payloadJson,
    payloadHash,
    status,
    attemptCount,
    lastError,
    createdAtMs,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'outbox_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<OutboxTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('op_id')) {
      context.handle(
        _opIdMeta,
        opId.isAcceptableOrUnknown(data['op_id']!, _opIdMeta),
      );
    } else if (isInserting) {
      context.missing(_opIdMeta);
    }
    if (data.containsKey('command_kind')) {
      context.handle(
        _commandKindMeta,
        commandKind.isAcceptableOrUnknown(
          data['command_kind']!,
          _commandKindMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_commandKindMeta);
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
    if (data.containsKey('payload_hash')) {
      context.handle(
        _payloadHashMeta,
        payloadHash.isAcceptableOrUnknown(
          data['payload_hash']!,
          _payloadHashMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadHashMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('attempt_count')) {
      context.handle(
        _attemptCountMeta,
        attemptCount.isAcceptableOrUnknown(
          data['attempt_count']!,
          _attemptCountMeta,
        ),
      );
    }
    if (data.containsKey('last_error')) {
      context.handle(
        _lastErrorMeta,
        lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {opId};
  @override
  OutboxTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OutboxTableData(
      opId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}op_id'],
      )!,
      commandKind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}command_kind'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      payloadHash: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_hash'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      attemptCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempt_count'],
      )!,
      lastError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error'],
      ),
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.bigInt,
        data['${effectivePrefix}created_at_ms'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.bigInt,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $OutboxTableTable createAlias(String alias) {
    return $OutboxTableTable(attachedDatabase, alias);
  }
}

class OutboxTableData extends DataClass implements Insertable<OutboxTableData> {
  final String opId;
  final String commandKind;
  final String payloadJson;
  final String payloadHash;
  final String status;
  final int attemptCount;
  final String? lastError;
  final BigInt createdAtMs;
  final BigInt updatedAtMs;
  const OutboxTableData({
    required this.opId,
    required this.commandKind,
    required this.payloadJson,
    required this.payloadHash,
    required this.status,
    required this.attemptCount,
    this.lastError,
    required this.createdAtMs,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['op_id'] = Variable<String>(opId);
    map['command_kind'] = Variable<String>(commandKind);
    map['payload_json'] = Variable<String>(payloadJson);
    map['payload_hash'] = Variable<String>(payloadHash);
    map['status'] = Variable<String>(status);
    map['attempt_count'] = Variable<int>(attemptCount);
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    map['created_at_ms'] = Variable<BigInt>(createdAtMs);
    map['updated_at_ms'] = Variable<BigInt>(updatedAtMs);
    return map;
  }

  OutboxTableCompanion toCompanion(bool nullToAbsent) {
    return OutboxTableCompanion(
      opId: Value(opId),
      commandKind: Value(commandKind),
      payloadJson: Value(payloadJson),
      payloadHash: Value(payloadHash),
      status: Value(status),
      attemptCount: Value(attemptCount),
      lastError: lastError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastError),
      createdAtMs: Value(createdAtMs),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory OutboxTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OutboxTableData(
      opId: serializer.fromJson<String>(json['opId']),
      commandKind: serializer.fromJson<String>(json['commandKind']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      payloadHash: serializer.fromJson<String>(json['payloadHash']),
      status: serializer.fromJson<String>(json['status']),
      attemptCount: serializer.fromJson<int>(json['attemptCount']),
      lastError: serializer.fromJson<String?>(json['lastError']),
      createdAtMs: serializer.fromJson<BigInt>(json['createdAtMs']),
      updatedAtMs: serializer.fromJson<BigInt>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'opId': serializer.toJson<String>(opId),
      'commandKind': serializer.toJson<String>(commandKind),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'payloadHash': serializer.toJson<String>(payloadHash),
      'status': serializer.toJson<String>(status),
      'attemptCount': serializer.toJson<int>(attemptCount),
      'lastError': serializer.toJson<String?>(lastError),
      'createdAtMs': serializer.toJson<BigInt>(createdAtMs),
      'updatedAtMs': serializer.toJson<BigInt>(updatedAtMs),
    };
  }

  OutboxTableData copyWith({
    String? opId,
    String? commandKind,
    String? payloadJson,
    String? payloadHash,
    String? status,
    int? attemptCount,
    Value<String?> lastError = const Value.absent(),
    BigInt? createdAtMs,
    BigInt? updatedAtMs,
  }) => OutboxTableData(
    opId: opId ?? this.opId,
    commandKind: commandKind ?? this.commandKind,
    payloadJson: payloadJson ?? this.payloadJson,
    payloadHash: payloadHash ?? this.payloadHash,
    status: status ?? this.status,
    attemptCount: attemptCount ?? this.attemptCount,
    lastError: lastError.present ? lastError.value : this.lastError,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  OutboxTableData copyWithCompanion(OutboxTableCompanion data) {
    return OutboxTableData(
      opId: data.opId.present ? data.opId.value : this.opId,
      commandKind: data.commandKind.present
          ? data.commandKind.value
          : this.commandKind,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      payloadHash: data.payloadHash.present
          ? data.payloadHash.value
          : this.payloadHash,
      status: data.status.present ? data.status.value : this.status,
      attemptCount: data.attemptCount.present
          ? data.attemptCount.value
          : this.attemptCount,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OutboxTableData(')
          ..write('opId: $opId, ')
          ..write('commandKind: $commandKind, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('payloadHash: $payloadHash, ')
          ..write('status: $status, ')
          ..write('attemptCount: $attemptCount, ')
          ..write('lastError: $lastError, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    opId,
    commandKind,
    payloadJson,
    payloadHash,
    status,
    attemptCount,
    lastError,
    createdAtMs,
    updatedAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OutboxTableData &&
          other.opId == this.opId &&
          other.commandKind == this.commandKind &&
          other.payloadJson == this.payloadJson &&
          other.payloadHash == this.payloadHash &&
          other.status == this.status &&
          other.attemptCount == this.attemptCount &&
          other.lastError == this.lastError &&
          other.createdAtMs == this.createdAtMs &&
          other.updatedAtMs == this.updatedAtMs);
}

class OutboxTableCompanion extends UpdateCompanion<OutboxTableData> {
  final Value<String> opId;
  final Value<String> commandKind;
  final Value<String> payloadJson;
  final Value<String> payloadHash;
  final Value<String> status;
  final Value<int> attemptCount;
  final Value<String?> lastError;
  final Value<BigInt> createdAtMs;
  final Value<BigInt> updatedAtMs;
  final Value<int> rowid;
  const OutboxTableCompanion({
    this.opId = const Value.absent(),
    this.commandKind = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.payloadHash = const Value.absent(),
    this.status = const Value.absent(),
    this.attemptCount = const Value.absent(),
    this.lastError = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  OutboxTableCompanion.insert({
    required String opId,
    required String commandKind,
    required String payloadJson,
    required String payloadHash,
    this.status = const Value.absent(),
    this.attemptCount = const Value.absent(),
    this.lastError = const Value.absent(),
    required BigInt createdAtMs,
    required BigInt updatedAtMs,
    this.rowid = const Value.absent(),
  }) : opId = Value(opId),
       commandKind = Value(commandKind),
       payloadJson = Value(payloadJson),
       payloadHash = Value(payloadHash),
       createdAtMs = Value(createdAtMs),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<OutboxTableData> custom({
    Expression<String>? opId,
    Expression<String>? commandKind,
    Expression<String>? payloadJson,
    Expression<String>? payloadHash,
    Expression<String>? status,
    Expression<int>? attemptCount,
    Expression<String>? lastError,
    Expression<BigInt>? createdAtMs,
    Expression<BigInt>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (opId != null) 'op_id': opId,
      if (commandKind != null) 'command_kind': commandKind,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (payloadHash != null) 'payload_hash': payloadHash,
      if (status != null) 'status': status,
      if (attemptCount != null) 'attempt_count': attemptCount,
      if (lastError != null) 'last_error': lastError,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  OutboxTableCompanion copyWith({
    Value<String>? opId,
    Value<String>? commandKind,
    Value<String>? payloadJson,
    Value<String>? payloadHash,
    Value<String>? status,
    Value<int>? attemptCount,
    Value<String?>? lastError,
    Value<BigInt>? createdAtMs,
    Value<BigInt>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return OutboxTableCompanion(
      opId: opId ?? this.opId,
      commandKind: commandKind ?? this.commandKind,
      payloadJson: payloadJson ?? this.payloadJson,
      payloadHash: payloadHash ?? this.payloadHash,
      status: status ?? this.status,
      attemptCount: attemptCount ?? this.attemptCount,
      lastError: lastError ?? this.lastError,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (opId.present) {
      map['op_id'] = Variable<String>(opId.value);
    }
    if (commandKind.present) {
      map['command_kind'] = Variable<String>(commandKind.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (payloadHash.present) {
      map['payload_hash'] = Variable<String>(payloadHash.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (attemptCount.present) {
      map['attempt_count'] = Variable<int>(attemptCount.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<BigInt>(createdAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<BigInt>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OutboxTableCompanion(')
          ..write('opId: $opId, ')
          ..write('commandKind: $commandKind, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('payloadHash: $payloadHash, ')
          ..write('status: $status, ')
          ..write('attemptCount: $attemptCount, ')
          ..write('lastError: $lastError, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReviewCandidatesTableTable extends ReviewCandidatesTable
    with TableInfo<$ReviewCandidatesTableTable, ReviewCandidatesTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReviewCandidatesTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _opIdMeta = const VerificationMeta('opId');
  @override
  late final GeneratedColumn<String> opId = GeneratedColumn<String>(
    'op_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  @override
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
    'reason',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  static const VerificationMeta _serverStateJsonMeta = const VerificationMeta(
    'serverStateJson',
  );
  @override
  late final GeneratedColumn<String> serverStateJson = GeneratedColumn<String>(
    'server_state_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<BigInt> createdAtMs = GeneratedColumn<BigInt>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.bigInt,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _resolvedMeta = const VerificationMeta(
    'resolved',
  );
  @override
  late final GeneratedColumn<bool> resolved = GeneratedColumn<bool>(
    'resolved',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("resolved" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    opId,
    reason,
    payloadJson,
    serverStateJson,
    createdAtMs,
    resolved,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'review_candidates_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReviewCandidatesTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('op_id')) {
      context.handle(
        _opIdMeta,
        opId.isAcceptableOrUnknown(data['op_id']!, _opIdMeta),
      );
    } else if (isInserting) {
      context.missing(_opIdMeta);
    }
    if (data.containsKey('reason')) {
      context.handle(
        _reasonMeta,
        reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta),
      );
    } else if (isInserting) {
      context.missing(_reasonMeta);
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
    if (data.containsKey('server_state_json')) {
      context.handle(
        _serverStateJsonMeta,
        serverStateJson.isAcceptableOrUnknown(
          data['server_state_json']!,
          _serverStateJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_serverStateJsonMeta);
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('resolved')) {
      context.handle(
        _resolvedMeta,
        resolved.isAcceptableOrUnknown(data['resolved']!, _resolvedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {opId};
  @override
  ReviewCandidatesTableData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReviewCandidatesTableData(
      opId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}op_id'],
      )!,
      reason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reason'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      serverStateJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_state_json'],
      )!,
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.bigInt,
        data['${effectivePrefix}created_at_ms'],
      )!,
      resolved: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}resolved'],
      )!,
    );
  }

  @override
  $ReviewCandidatesTableTable createAlias(String alias) {
    return $ReviewCandidatesTableTable(attachedDatabase, alias);
  }
}

class ReviewCandidatesTableData extends DataClass
    implements Insertable<ReviewCandidatesTableData> {
  final String opId;
  final String reason;
  final String payloadJson;
  final String serverStateJson;
  final BigInt createdAtMs;
  final bool resolved;
  const ReviewCandidatesTableData({
    required this.opId,
    required this.reason,
    required this.payloadJson,
    required this.serverStateJson,
    required this.createdAtMs,
    required this.resolved,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['op_id'] = Variable<String>(opId);
    map['reason'] = Variable<String>(reason);
    map['payload_json'] = Variable<String>(payloadJson);
    map['server_state_json'] = Variable<String>(serverStateJson);
    map['created_at_ms'] = Variable<BigInt>(createdAtMs);
    map['resolved'] = Variable<bool>(resolved);
    return map;
  }

  ReviewCandidatesTableCompanion toCompanion(bool nullToAbsent) {
    return ReviewCandidatesTableCompanion(
      opId: Value(opId),
      reason: Value(reason),
      payloadJson: Value(payloadJson),
      serverStateJson: Value(serverStateJson),
      createdAtMs: Value(createdAtMs),
      resolved: Value(resolved),
    );
  }

  factory ReviewCandidatesTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReviewCandidatesTableData(
      opId: serializer.fromJson<String>(json['opId']),
      reason: serializer.fromJson<String>(json['reason']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      serverStateJson: serializer.fromJson<String>(json['serverStateJson']),
      createdAtMs: serializer.fromJson<BigInt>(json['createdAtMs']),
      resolved: serializer.fromJson<bool>(json['resolved']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'opId': serializer.toJson<String>(opId),
      'reason': serializer.toJson<String>(reason),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'serverStateJson': serializer.toJson<String>(serverStateJson),
      'createdAtMs': serializer.toJson<BigInt>(createdAtMs),
      'resolved': serializer.toJson<bool>(resolved),
    };
  }

  ReviewCandidatesTableData copyWith({
    String? opId,
    String? reason,
    String? payloadJson,
    String? serverStateJson,
    BigInt? createdAtMs,
    bool? resolved,
  }) => ReviewCandidatesTableData(
    opId: opId ?? this.opId,
    reason: reason ?? this.reason,
    payloadJson: payloadJson ?? this.payloadJson,
    serverStateJson: serverStateJson ?? this.serverStateJson,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    resolved: resolved ?? this.resolved,
  );
  ReviewCandidatesTableData copyWithCompanion(
    ReviewCandidatesTableCompanion data,
  ) {
    return ReviewCandidatesTableData(
      opId: data.opId.present ? data.opId.value : this.opId,
      reason: data.reason.present ? data.reason.value : this.reason,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      serverStateJson: data.serverStateJson.present
          ? data.serverStateJson.value
          : this.serverStateJson,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      resolved: data.resolved.present ? data.resolved.value : this.resolved,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReviewCandidatesTableData(')
          ..write('opId: $opId, ')
          ..write('reason: $reason, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('serverStateJson: $serverStateJson, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('resolved: $resolved')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    opId,
    reason,
    payloadJson,
    serverStateJson,
    createdAtMs,
    resolved,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReviewCandidatesTableData &&
          other.opId == this.opId &&
          other.reason == this.reason &&
          other.payloadJson == this.payloadJson &&
          other.serverStateJson == this.serverStateJson &&
          other.createdAtMs == this.createdAtMs &&
          other.resolved == this.resolved);
}

class ReviewCandidatesTableCompanion
    extends UpdateCompanion<ReviewCandidatesTableData> {
  final Value<String> opId;
  final Value<String> reason;
  final Value<String> payloadJson;
  final Value<String> serverStateJson;
  final Value<BigInt> createdAtMs;
  final Value<bool> resolved;
  final Value<int> rowid;
  const ReviewCandidatesTableCompanion({
    this.opId = const Value.absent(),
    this.reason = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.serverStateJson = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.resolved = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReviewCandidatesTableCompanion.insert({
    required String opId,
    required String reason,
    required String payloadJson,
    required String serverStateJson,
    required BigInt createdAtMs,
    this.resolved = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : opId = Value(opId),
       reason = Value(reason),
       payloadJson = Value(payloadJson),
       serverStateJson = Value(serverStateJson),
       createdAtMs = Value(createdAtMs);
  static Insertable<ReviewCandidatesTableData> custom({
    Expression<String>? opId,
    Expression<String>? reason,
    Expression<String>? payloadJson,
    Expression<String>? serverStateJson,
    Expression<BigInt>? createdAtMs,
    Expression<bool>? resolved,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (opId != null) 'op_id': opId,
      if (reason != null) 'reason': reason,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (serverStateJson != null) 'server_state_json': serverStateJson,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (resolved != null) 'resolved': resolved,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReviewCandidatesTableCompanion copyWith({
    Value<String>? opId,
    Value<String>? reason,
    Value<String>? payloadJson,
    Value<String>? serverStateJson,
    Value<BigInt>? createdAtMs,
    Value<bool>? resolved,
    Value<int>? rowid,
  }) {
    return ReviewCandidatesTableCompanion(
      opId: opId ?? this.opId,
      reason: reason ?? this.reason,
      payloadJson: payloadJson ?? this.payloadJson,
      serverStateJson: serverStateJson ?? this.serverStateJson,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      resolved: resolved ?? this.resolved,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (opId.present) {
      map['op_id'] = Variable<String>(opId.value);
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (serverStateJson.present) {
      map['server_state_json'] = Variable<String>(serverStateJson.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<BigInt>(createdAtMs.value);
    }
    if (resolved.present) {
      map['resolved'] = Variable<bool>(resolved.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReviewCandidatesTableCompanion(')
          ..write('opId: $opId, ')
          ..write('reason: $reason, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('serverStateJson: $serverStateJson, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('resolved: $resolved, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RemindersTableTable extends RemindersTable
    with TableInfo<$RemindersTableTable, RemindersTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RemindersTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _obligationIdMeta = const VerificationMeta(
    'obligationId',
  );
  @override
  late final GeneratedColumn<String> obligationId = GeneratedColumn<String>(
    'obligation_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _remindAtIsoMeta = const VerificationMeta(
    'remindAtIso',
  );
  @override
  late final GeneratedColumn<String> remindAtIso = GeneratedColumn<String>(
    'remind_at_iso',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _showDetailsOnLockScreenMeta =
      const VerificationMeta('showDetailsOnLockScreen');
  @override
  late final GeneratedColumn<bool> showDetailsOnLockScreen =
      GeneratedColumn<bool>(
        'show_details_on_lock_screen',
        aliasedName,
        false,
        type: DriftSqlType.bool,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("show_details_on_lock_screen" IN (0, 1))',
        ),
        defaultValue: const Constant(false),
      );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    obligationId,
    remindAtIso,
    enabled,
    showDetailsOnLockScreen,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reminders_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<RemindersTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('obligation_id')) {
      context.handle(
        _obligationIdMeta,
        obligationId.isAcceptableOrUnknown(
          data['obligation_id']!,
          _obligationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_obligationIdMeta);
    }
    if (data.containsKey('remind_at_iso')) {
      context.handle(
        _remindAtIsoMeta,
        remindAtIso.isAcceptableOrUnknown(
          data['remind_at_iso']!,
          _remindAtIsoMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_remindAtIsoMeta);
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('show_details_on_lock_screen')) {
      context.handle(
        _showDetailsOnLockScreenMeta,
        showDetailsOnLockScreen.isAcceptableOrUnknown(
          data['show_details_on_lock_screen']!,
          _showDetailsOnLockScreenMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RemindersTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RemindersTableData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      obligationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}obligation_id'],
      )!,
      remindAtIso: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}remind_at_iso'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      showDetailsOnLockScreen: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}show_details_on_lock_screen'],
      )!,
    );
  }

  @override
  $RemindersTableTable createAlias(String alias) {
    return $RemindersTableTable(attachedDatabase, alias);
  }
}

class RemindersTableData extends DataClass
    implements Insertable<RemindersTableData> {
  final String id;
  final String obligationId;
  final String remindAtIso;
  final bool enabled;
  final bool showDetailsOnLockScreen;
  const RemindersTableData({
    required this.id,
    required this.obligationId,
    required this.remindAtIso,
    required this.enabled,
    required this.showDetailsOnLockScreen,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['obligation_id'] = Variable<String>(obligationId);
    map['remind_at_iso'] = Variable<String>(remindAtIso);
    map['enabled'] = Variable<bool>(enabled);
    map['show_details_on_lock_screen'] = Variable<bool>(
      showDetailsOnLockScreen,
    );
    return map;
  }

  RemindersTableCompanion toCompanion(bool nullToAbsent) {
    return RemindersTableCompanion(
      id: Value(id),
      obligationId: Value(obligationId),
      remindAtIso: Value(remindAtIso),
      enabled: Value(enabled),
      showDetailsOnLockScreen: Value(showDetailsOnLockScreen),
    );
  }

  factory RemindersTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RemindersTableData(
      id: serializer.fromJson<String>(json['id']),
      obligationId: serializer.fromJson<String>(json['obligationId']),
      remindAtIso: serializer.fromJson<String>(json['remindAtIso']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      showDetailsOnLockScreen: serializer.fromJson<bool>(
        json['showDetailsOnLockScreen'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'obligationId': serializer.toJson<String>(obligationId),
      'remindAtIso': serializer.toJson<String>(remindAtIso),
      'enabled': serializer.toJson<bool>(enabled),
      'showDetailsOnLockScreen': serializer.toJson<bool>(
        showDetailsOnLockScreen,
      ),
    };
  }

  RemindersTableData copyWith({
    String? id,
    String? obligationId,
    String? remindAtIso,
    bool? enabled,
    bool? showDetailsOnLockScreen,
  }) => RemindersTableData(
    id: id ?? this.id,
    obligationId: obligationId ?? this.obligationId,
    remindAtIso: remindAtIso ?? this.remindAtIso,
    enabled: enabled ?? this.enabled,
    showDetailsOnLockScreen:
        showDetailsOnLockScreen ?? this.showDetailsOnLockScreen,
  );
  RemindersTableData copyWithCompanion(RemindersTableCompanion data) {
    return RemindersTableData(
      id: data.id.present ? data.id.value : this.id,
      obligationId: data.obligationId.present
          ? data.obligationId.value
          : this.obligationId,
      remindAtIso: data.remindAtIso.present
          ? data.remindAtIso.value
          : this.remindAtIso,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      showDetailsOnLockScreen: data.showDetailsOnLockScreen.present
          ? data.showDetailsOnLockScreen.value
          : this.showDetailsOnLockScreen,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RemindersTableData(')
          ..write('id: $id, ')
          ..write('obligationId: $obligationId, ')
          ..write('remindAtIso: $remindAtIso, ')
          ..write('enabled: $enabled, ')
          ..write('showDetailsOnLockScreen: $showDetailsOnLockScreen')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    obligationId,
    remindAtIso,
    enabled,
    showDetailsOnLockScreen,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RemindersTableData &&
          other.id == this.id &&
          other.obligationId == this.obligationId &&
          other.remindAtIso == this.remindAtIso &&
          other.enabled == this.enabled &&
          other.showDetailsOnLockScreen == this.showDetailsOnLockScreen);
}

class RemindersTableCompanion extends UpdateCompanion<RemindersTableData> {
  final Value<String> id;
  final Value<String> obligationId;
  final Value<String> remindAtIso;
  final Value<bool> enabled;
  final Value<bool> showDetailsOnLockScreen;
  final Value<int> rowid;
  const RemindersTableCompanion({
    this.id = const Value.absent(),
    this.obligationId = const Value.absent(),
    this.remindAtIso = const Value.absent(),
    this.enabled = const Value.absent(),
    this.showDetailsOnLockScreen = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RemindersTableCompanion.insert({
    required String id,
    required String obligationId,
    required String remindAtIso,
    this.enabled = const Value.absent(),
    this.showDetailsOnLockScreen = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       obligationId = Value(obligationId),
       remindAtIso = Value(remindAtIso);
  static Insertable<RemindersTableData> custom({
    Expression<String>? id,
    Expression<String>? obligationId,
    Expression<String>? remindAtIso,
    Expression<bool>? enabled,
    Expression<bool>? showDetailsOnLockScreen,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (obligationId != null) 'obligation_id': obligationId,
      if (remindAtIso != null) 'remind_at_iso': remindAtIso,
      if (enabled != null) 'enabled': enabled,
      if (showDetailsOnLockScreen != null)
        'show_details_on_lock_screen': showDetailsOnLockScreen,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RemindersTableCompanion copyWith({
    Value<String>? id,
    Value<String>? obligationId,
    Value<String>? remindAtIso,
    Value<bool>? enabled,
    Value<bool>? showDetailsOnLockScreen,
    Value<int>? rowid,
  }) {
    return RemindersTableCompanion(
      id: id ?? this.id,
      obligationId: obligationId ?? this.obligationId,
      remindAtIso: remindAtIso ?? this.remindAtIso,
      enabled: enabled ?? this.enabled,
      showDetailsOnLockScreen:
          showDetailsOnLockScreen ?? this.showDetailsOnLockScreen,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (obligationId.present) {
      map['obligation_id'] = Variable<String>(obligationId.value);
    }
    if (remindAtIso.present) {
      map['remind_at_iso'] = Variable<String>(remindAtIso.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (showDetailsOnLockScreen.present) {
      map['show_details_on_lock_screen'] = Variable<bool>(
        showDetailsOnLockScreen.value,
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RemindersTableCompanion(')
          ..write('id: $id, ')
          ..write('obligationId: $obligationId, ')
          ..write('remindAtIso: $remindAtIso, ')
          ..write('enabled: $enabled, ')
          ..write('showDetailsOnLockScreen: $showDetailsOnLockScreen, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$HisaabDatabase extends GeneratedDatabase {
  _$HisaabDatabase(QueryExecutor e) : super(e);
  $HisaabDatabaseManager get managers => $HisaabDatabaseManager(this);
  late final $VaultMetaTableTable vaultMetaTable = $VaultMetaTableTable(this);
  late final $AccountsTableTable accountsTable = $AccountsTableTable(this);
  late final $PeopleTableTable peopleTable = $PeopleTableTable(this);
  late final $ObligationsTableTable obligationsTable = $ObligationsTableTable(
    this,
  );
  late final $CategoriesTableTable categoriesTable = $CategoriesTableTable(
    this,
  );
  late final $BudgetRulesTableTable budgetRulesTable = $BudgetRulesTableTable(
    this,
  );
  late final $BudgetAlertsSentTableTable budgetAlertsSentTable =
      $BudgetAlertsSentTableTable(this);
  late final $LedgerEntriesTableTable ledgerEntriesTable =
      $LedgerEntriesTableTable(this);
  late final $OutboxTableTable outboxTable = $OutboxTableTable(this);
  late final $ReviewCandidatesTableTable reviewCandidatesTable =
      $ReviewCandidatesTableTable(this);
  late final $RemindersTableTable remindersTable = $RemindersTableTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    vaultMetaTable,
    accountsTable,
    peopleTable,
    obligationsTable,
    categoriesTable,
    budgetRulesTable,
    budgetAlertsSentTable,
    ledgerEntriesTable,
    outboxTable,
    reviewCandidatesTable,
    remindersTable,
  ];
}

typedef $$VaultMetaTableTableCreateCompanionBuilder =
    VaultMetaTableCompanion Function({
      required String vaultId,
      required String ownerId,
      Value<String> currencyCode,
      Value<int> minorDigits,
      Value<BigInt> lastCursor,
      Value<int> restoreEpoch,
      Value<String> vaultStatus,
      Value<bool> hideAmounts,
      Value<String> themePreference,
      Value<bool> soundsEnabled,
      Value<bool> hapticsEnabled,
      Value<bool> notificationDetailPreview,
      Value<int> rowid,
    });
typedef $$VaultMetaTableTableUpdateCompanionBuilder =
    VaultMetaTableCompanion Function({
      Value<String> vaultId,
      Value<String> ownerId,
      Value<String> currencyCode,
      Value<int> minorDigits,
      Value<BigInt> lastCursor,
      Value<int> restoreEpoch,
      Value<String> vaultStatus,
      Value<bool> hideAmounts,
      Value<String> themePreference,
      Value<bool> soundsEnabled,
      Value<bool> hapticsEnabled,
      Value<bool> notificationDetailPreview,
      Value<int> rowid,
    });

class $$VaultMetaTableTableFilterComposer
    extends Composer<_$HisaabDatabase, $VaultMetaTableTable> {
  $$VaultMetaTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get vaultId => $composableBuilder(
    column: $table.vaultId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currencyCode => $composableBuilder(
    column: $table.currencyCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get minorDigits => $composableBuilder(
    column: $table.minorDigits,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<BigInt> get lastCursor => $composableBuilder(
    column: $table.lastCursor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get restoreEpoch => $composableBuilder(
    column: $table.restoreEpoch,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get vaultStatus => $composableBuilder(
    column: $table.vaultStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get hideAmounts => $composableBuilder(
    column: $table.hideAmounts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get themePreference => $composableBuilder(
    column: $table.themePreference,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get soundsEnabled => $composableBuilder(
    column: $table.soundsEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get hapticsEnabled => $composableBuilder(
    column: $table.hapticsEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get notificationDetailPreview => $composableBuilder(
    column: $table.notificationDetailPreview,
    builder: (column) => ColumnFilters(column),
  );
}

class $$VaultMetaTableTableOrderingComposer
    extends Composer<_$HisaabDatabase, $VaultMetaTableTable> {
  $$VaultMetaTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get vaultId => $composableBuilder(
    column: $table.vaultId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currencyCode => $composableBuilder(
    column: $table.currencyCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get minorDigits => $composableBuilder(
    column: $table.minorDigits,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<BigInt> get lastCursor => $composableBuilder(
    column: $table.lastCursor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get restoreEpoch => $composableBuilder(
    column: $table.restoreEpoch,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get vaultStatus => $composableBuilder(
    column: $table.vaultStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get hideAmounts => $composableBuilder(
    column: $table.hideAmounts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get themePreference => $composableBuilder(
    column: $table.themePreference,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get soundsEnabled => $composableBuilder(
    column: $table.soundsEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get hapticsEnabled => $composableBuilder(
    column: $table.hapticsEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get notificationDetailPreview => $composableBuilder(
    column: $table.notificationDetailPreview,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$VaultMetaTableTableAnnotationComposer
    extends Composer<_$HisaabDatabase, $VaultMetaTableTable> {
  $$VaultMetaTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get vaultId =>
      $composableBuilder(column: $table.vaultId, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);

  GeneratedColumn<String> get currencyCode => $composableBuilder(
    column: $table.currencyCode,
    builder: (column) => column,
  );

  GeneratedColumn<int> get minorDigits => $composableBuilder(
    column: $table.minorDigits,
    builder: (column) => column,
  );

  GeneratedColumn<BigInt> get lastCursor => $composableBuilder(
    column: $table.lastCursor,
    builder: (column) => column,
  );

  GeneratedColumn<int> get restoreEpoch => $composableBuilder(
    column: $table.restoreEpoch,
    builder: (column) => column,
  );

  GeneratedColumn<String> get vaultStatus => $composableBuilder(
    column: $table.vaultStatus,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get hideAmounts => $composableBuilder(
    column: $table.hideAmounts,
    builder: (column) => column,
  );

  GeneratedColumn<String> get themePreference => $composableBuilder(
    column: $table.themePreference,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get soundsEnabled => $composableBuilder(
    column: $table.soundsEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get hapticsEnabled => $composableBuilder(
    column: $table.hapticsEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get notificationDetailPreview => $composableBuilder(
    column: $table.notificationDetailPreview,
    builder: (column) => column,
  );
}

class $$VaultMetaTableTableTableManager
    extends
        RootTableManager<
          _$HisaabDatabase,
          $VaultMetaTableTable,
          VaultMetaTableData,
          $$VaultMetaTableTableFilterComposer,
          $$VaultMetaTableTableOrderingComposer,
          $$VaultMetaTableTableAnnotationComposer,
          $$VaultMetaTableTableCreateCompanionBuilder,
          $$VaultMetaTableTableUpdateCompanionBuilder,
          (
            VaultMetaTableData,
            BaseReferences<
              _$HisaabDatabase,
              $VaultMetaTableTable,
              VaultMetaTableData
            >,
          ),
          VaultMetaTableData,
          PrefetchHooks Function()
        > {
  $$VaultMetaTableTableTableManager(
    _$HisaabDatabase db,
    $VaultMetaTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$VaultMetaTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$VaultMetaTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$VaultMetaTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> vaultId = const Value.absent(),
                Value<String> ownerId = const Value.absent(),
                Value<String> currencyCode = const Value.absent(),
                Value<int> minorDigits = const Value.absent(),
                Value<BigInt> lastCursor = const Value.absent(),
                Value<int> restoreEpoch = const Value.absent(),
                Value<String> vaultStatus = const Value.absent(),
                Value<bool> hideAmounts = const Value.absent(),
                Value<String> themePreference = const Value.absent(),
                Value<bool> soundsEnabled = const Value.absent(),
                Value<bool> hapticsEnabled = const Value.absent(),
                Value<bool> notificationDetailPreview = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => VaultMetaTableCompanion(
                vaultId: vaultId,
                ownerId: ownerId,
                currencyCode: currencyCode,
                minorDigits: minorDigits,
                lastCursor: lastCursor,
                restoreEpoch: restoreEpoch,
                vaultStatus: vaultStatus,
                hideAmounts: hideAmounts,
                themePreference: themePreference,
                soundsEnabled: soundsEnabled,
                hapticsEnabled: hapticsEnabled,
                notificationDetailPreview: notificationDetailPreview,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String vaultId,
                required String ownerId,
                Value<String> currencyCode = const Value.absent(),
                Value<int> minorDigits = const Value.absent(),
                Value<BigInt> lastCursor = const Value.absent(),
                Value<int> restoreEpoch = const Value.absent(),
                Value<String> vaultStatus = const Value.absent(),
                Value<bool> hideAmounts = const Value.absent(),
                Value<String> themePreference = const Value.absent(),
                Value<bool> soundsEnabled = const Value.absent(),
                Value<bool> hapticsEnabled = const Value.absent(),
                Value<bool> notificationDetailPreview = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => VaultMetaTableCompanion.insert(
                vaultId: vaultId,
                ownerId: ownerId,
                currencyCode: currencyCode,
                minorDigits: minorDigits,
                lastCursor: lastCursor,
                restoreEpoch: restoreEpoch,
                vaultStatus: vaultStatus,
                hideAmounts: hideAmounts,
                themePreference: themePreference,
                soundsEnabled: soundsEnabled,
                hapticsEnabled: hapticsEnabled,
                notificationDetailPreview: notificationDetailPreview,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$VaultMetaTableTable, VaultMetaTableData>(table),
                  BaseReferences<
                    _$HisaabDatabase,
                    $VaultMetaTableTable,
                    VaultMetaTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$VaultMetaTableTableProcessedTableManager =
    ProcessedTableManager<
      _$HisaabDatabase,
      $VaultMetaTableTable,
      VaultMetaTableData,
      $$VaultMetaTableTableFilterComposer,
      $$VaultMetaTableTableOrderingComposer,
      $$VaultMetaTableTableAnnotationComposer,
      $$VaultMetaTableTableCreateCompanionBuilder,
      $$VaultMetaTableTableUpdateCompanionBuilder,
      (
        VaultMetaTableData,
        BaseReferences<
          _$HisaabDatabase,
          $VaultMetaTableTable,
          VaultMetaTableData
        >,
      ),
      VaultMetaTableData,
      PrefetchHooks Function()
    >;
typedef $$AccountsTableTableCreateCompanionBuilder =
    AccountsTableCompanion Function({
      required String id,
      required String name,
      required String kind,
      required BigInt balanceMinor,
      required String openingDate,
      Value<String?> lastValuationDate,
      Value<bool> archived,
      Value<int> revision,
      Value<int> rowid,
    });
typedef $$AccountsTableTableUpdateCompanionBuilder =
    AccountsTableCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> kind,
      Value<BigInt> balanceMinor,
      Value<String> openingDate,
      Value<String?> lastValuationDate,
      Value<bool> archived,
      Value<int> revision,
      Value<int> rowid,
    });

class $$AccountsTableTableFilterComposer
    extends Composer<_$HisaabDatabase, $AccountsTableTable> {
  $$AccountsTableTableFilterComposer({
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

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<BigInt> get balanceMinor => $composableBuilder(
    column: $table.balanceMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get openingDate => $composableBuilder(
    column: $table.openingDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastValuationDate => $composableBuilder(
    column: $table.lastValuationDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get archived => $composableBuilder(
    column: $table.archived,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AccountsTableTableOrderingComposer
    extends Composer<_$HisaabDatabase, $AccountsTableTable> {
  $$AccountsTableTableOrderingComposer({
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

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<BigInt> get balanceMinor => $composableBuilder(
    column: $table.balanceMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get openingDate => $composableBuilder(
    column: $table.openingDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastValuationDate => $composableBuilder(
    column: $table.lastValuationDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get archived => $composableBuilder(
    column: $table.archived,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AccountsTableTableAnnotationComposer
    extends Composer<_$HisaabDatabase, $AccountsTableTable> {
  $$AccountsTableTableAnnotationComposer({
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

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<BigInt> get balanceMinor => $composableBuilder(
    column: $table.balanceMinor,
    builder: (column) => column,
  );

  GeneratedColumn<String> get openingDate => $composableBuilder(
    column: $table.openingDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastValuationDate => $composableBuilder(
    column: $table.lastValuationDate,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get archived =>
      $composableBuilder(column: $table.archived, builder: (column) => column);

  GeneratedColumn<int> get revision =>
      $composableBuilder(column: $table.revision, builder: (column) => column);
}

class $$AccountsTableTableTableManager
    extends
        RootTableManager<
          _$HisaabDatabase,
          $AccountsTableTable,
          AccountsTableData,
          $$AccountsTableTableFilterComposer,
          $$AccountsTableTableOrderingComposer,
          $$AccountsTableTableAnnotationComposer,
          $$AccountsTableTableCreateCompanionBuilder,
          $$AccountsTableTableUpdateCompanionBuilder,
          (
            AccountsTableData,
            BaseReferences<
              _$HisaabDatabase,
              $AccountsTableTable,
              AccountsTableData
            >,
          ),
          AccountsTableData,
          PrefetchHooks Function()
        > {
  $$AccountsTableTableTableManager(
    _$HisaabDatabase db,
    $AccountsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AccountsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AccountsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AccountsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<BigInt> balanceMinor = const Value.absent(),
                Value<String> openingDate = const Value.absent(),
                Value<String?> lastValuationDate = const Value.absent(),
                Value<bool> archived = const Value.absent(),
                Value<int> revision = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AccountsTableCompanion(
                id: id,
                name: name,
                kind: kind,
                balanceMinor: balanceMinor,
                openingDate: openingDate,
                lastValuationDate: lastValuationDate,
                archived: archived,
                revision: revision,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String kind,
                required BigInt balanceMinor,
                required String openingDate,
                Value<String?> lastValuationDate = const Value.absent(),
                Value<bool> archived = const Value.absent(),
                Value<int> revision = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AccountsTableCompanion.insert(
                id: id,
                name: name,
                kind: kind,
                balanceMinor: balanceMinor,
                openingDate: openingDate,
                lastValuationDate: lastValuationDate,
                archived: archived,
                revision: revision,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AccountsTableTable, AccountsTableData>(table),
                  BaseReferences<
                    _$HisaabDatabase,
                    $AccountsTableTable,
                    AccountsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AccountsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$HisaabDatabase,
      $AccountsTableTable,
      AccountsTableData,
      $$AccountsTableTableFilterComposer,
      $$AccountsTableTableOrderingComposer,
      $$AccountsTableTableAnnotationComposer,
      $$AccountsTableTableCreateCompanionBuilder,
      $$AccountsTableTableUpdateCompanionBuilder,
      (
        AccountsTableData,
        BaseReferences<
          _$HisaabDatabase,
          $AccountsTableTable,
          AccountsTableData
        >,
      ),
      AccountsTableData,
      PrefetchHooks Function()
    >;
typedef $$PeopleTableTableCreateCompanionBuilder =
    PeopleTableCompanion Function({
      required String id,
      required String name,
      Value<String> relationship,
      required String avatarColorHex,
      required int avatarSeed,
      Value<String?> photoPath,
      Value<bool> archived,
      Value<int> revision,
      Value<int> rowid,
    });
typedef $$PeopleTableTableUpdateCompanionBuilder =
    PeopleTableCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> relationship,
      Value<String> avatarColorHex,
      Value<int> avatarSeed,
      Value<String?> photoPath,
      Value<bool> archived,
      Value<int> revision,
      Value<int> rowid,
    });

class $$PeopleTableTableFilterComposer
    extends Composer<_$HisaabDatabase, $PeopleTableTable> {
  $$PeopleTableTableFilterComposer({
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

  ColumnFilters<String> get relationship => $composableBuilder(
    column: $table.relationship,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get avatarColorHex => $composableBuilder(
    column: $table.avatarColorHex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get avatarSeed => $composableBuilder(
    column: $table.avatarSeed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get photoPath => $composableBuilder(
    column: $table.photoPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get archived => $composableBuilder(
    column: $table.archived,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PeopleTableTableOrderingComposer
    extends Composer<_$HisaabDatabase, $PeopleTableTable> {
  $$PeopleTableTableOrderingComposer({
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

  ColumnOrderings<String> get relationship => $composableBuilder(
    column: $table.relationship,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get avatarColorHex => $composableBuilder(
    column: $table.avatarColorHex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get avatarSeed => $composableBuilder(
    column: $table.avatarSeed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get photoPath => $composableBuilder(
    column: $table.photoPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get archived => $composableBuilder(
    column: $table.archived,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PeopleTableTableAnnotationComposer
    extends Composer<_$HisaabDatabase, $PeopleTableTable> {
  $$PeopleTableTableAnnotationComposer({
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

  GeneratedColumn<String> get relationship => $composableBuilder(
    column: $table.relationship,
    builder: (column) => column,
  );

  GeneratedColumn<String> get avatarColorHex => $composableBuilder(
    column: $table.avatarColorHex,
    builder: (column) => column,
  );

  GeneratedColumn<int> get avatarSeed => $composableBuilder(
    column: $table.avatarSeed,
    builder: (column) => column,
  );

  GeneratedColumn<String> get photoPath =>
      $composableBuilder(column: $table.photoPath, builder: (column) => column);

  GeneratedColumn<bool> get archived =>
      $composableBuilder(column: $table.archived, builder: (column) => column);

  GeneratedColumn<int> get revision =>
      $composableBuilder(column: $table.revision, builder: (column) => column);
}

class $$PeopleTableTableTableManager
    extends
        RootTableManager<
          _$HisaabDatabase,
          $PeopleTableTable,
          PeopleTableData,
          $$PeopleTableTableFilterComposer,
          $$PeopleTableTableOrderingComposer,
          $$PeopleTableTableAnnotationComposer,
          $$PeopleTableTableCreateCompanionBuilder,
          $$PeopleTableTableUpdateCompanionBuilder,
          (
            PeopleTableData,
            BaseReferences<
              _$HisaabDatabase,
              $PeopleTableTable,
              PeopleTableData
            >,
          ),
          PeopleTableData,
          PrefetchHooks Function()
        > {
  $$PeopleTableTableTableManager(_$HisaabDatabase db, $PeopleTableTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PeopleTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PeopleTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PeopleTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> relationship = const Value.absent(),
                Value<String> avatarColorHex = const Value.absent(),
                Value<int> avatarSeed = const Value.absent(),
                Value<String?> photoPath = const Value.absent(),
                Value<bool> archived = const Value.absent(),
                Value<int> revision = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PeopleTableCompanion(
                id: id,
                name: name,
                relationship: relationship,
                avatarColorHex: avatarColorHex,
                avatarSeed: avatarSeed,
                photoPath: photoPath,
                archived: archived,
                revision: revision,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String> relationship = const Value.absent(),
                required String avatarColorHex,
                required int avatarSeed,
                Value<String?> photoPath = const Value.absent(),
                Value<bool> archived = const Value.absent(),
                Value<int> revision = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PeopleTableCompanion.insert(
                id: id,
                name: name,
                relationship: relationship,
                avatarColorHex: avatarColorHex,
                avatarSeed: avatarSeed,
                photoPath: photoPath,
                archived: archived,
                revision: revision,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PeopleTableTable, PeopleTableData>(table),
                  BaseReferences<
                    _$HisaabDatabase,
                    $PeopleTableTable,
                    PeopleTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PeopleTableTableProcessedTableManager =
    ProcessedTableManager<
      _$HisaabDatabase,
      $PeopleTableTable,
      PeopleTableData,
      $$PeopleTableTableFilterComposer,
      $$PeopleTableTableOrderingComposer,
      $$PeopleTableTableAnnotationComposer,
      $$PeopleTableTableCreateCompanionBuilder,
      $$PeopleTableTableUpdateCompanionBuilder,
      (
        PeopleTableData,
        BaseReferences<_$HisaabDatabase, $PeopleTableTable, PeopleTableData>,
      ),
      PeopleTableData,
      PrefetchHooks Function()
    >;
typedef $$ObligationsTableTableCreateCompanionBuilder =
    ObligationsTableCompanion Function({
      required String id,
      Value<String?> personId,
      required String title,
      required String direction,
      required String origin,
      required BigInt originalMinor,
      required BigInt remainingMinor,
      required String createdDate,
      Value<String?> dueDate,
      Value<String?> defaultCategoryId,
      Value<bool> archived,
      Value<int> revision,
      Value<int> createdSeq,
      Value<int> rowid,
    });
typedef $$ObligationsTableTableUpdateCompanionBuilder =
    ObligationsTableCompanion Function({
      Value<String> id,
      Value<String?> personId,
      Value<String> title,
      Value<String> direction,
      Value<String> origin,
      Value<BigInt> originalMinor,
      Value<BigInt> remainingMinor,
      Value<String> createdDate,
      Value<String?> dueDate,
      Value<String?> defaultCategoryId,
      Value<bool> archived,
      Value<int> revision,
      Value<int> createdSeq,
      Value<int> rowid,
    });

class $$ObligationsTableTableFilterComposer
    extends Composer<_$HisaabDatabase, $ObligationsTableTable> {
  $$ObligationsTableTableFilterComposer({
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

  ColumnFilters<String> get personId => $composableBuilder(
    column: $table.personId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get direction => $composableBuilder(
    column: $table.direction,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<BigInt> get originalMinor => $composableBuilder(
    column: $table.originalMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<BigInt> get remainingMinor => $composableBuilder(
    column: $table.remainingMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdDate => $composableBuilder(
    column: $table.createdDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dueDate => $composableBuilder(
    column: $table.dueDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get defaultCategoryId => $composableBuilder(
    column: $table.defaultCategoryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get archived => $composableBuilder(
    column: $table.archived,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdSeq => $composableBuilder(
    column: $table.createdSeq,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ObligationsTableTableOrderingComposer
    extends Composer<_$HisaabDatabase, $ObligationsTableTable> {
  $$ObligationsTableTableOrderingComposer({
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

  ColumnOrderings<String> get personId => $composableBuilder(
    column: $table.personId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get direction => $composableBuilder(
    column: $table.direction,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<BigInt> get originalMinor => $composableBuilder(
    column: $table.originalMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<BigInt> get remainingMinor => $composableBuilder(
    column: $table.remainingMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdDate => $composableBuilder(
    column: $table.createdDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dueDate => $composableBuilder(
    column: $table.dueDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get defaultCategoryId => $composableBuilder(
    column: $table.defaultCategoryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get archived => $composableBuilder(
    column: $table.archived,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdSeq => $composableBuilder(
    column: $table.createdSeq,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ObligationsTableTableAnnotationComposer
    extends Composer<_$HisaabDatabase, $ObligationsTableTable> {
  $$ObligationsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get personId =>
      $composableBuilder(column: $table.personId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get direction =>
      $composableBuilder(column: $table.direction, builder: (column) => column);

  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);

  GeneratedColumn<BigInt> get originalMinor => $composableBuilder(
    column: $table.originalMinor,
    builder: (column) => column,
  );

  GeneratedColumn<BigInt> get remainingMinor => $composableBuilder(
    column: $table.remainingMinor,
    builder: (column) => column,
  );

  GeneratedColumn<String> get createdDate => $composableBuilder(
    column: $table.createdDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get dueDate =>
      $composableBuilder(column: $table.dueDate, builder: (column) => column);

  GeneratedColumn<String> get defaultCategoryId => $composableBuilder(
    column: $table.defaultCategoryId,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get archived =>
      $composableBuilder(column: $table.archived, builder: (column) => column);

  GeneratedColumn<int> get revision =>
      $composableBuilder(column: $table.revision, builder: (column) => column);

  GeneratedColumn<int> get createdSeq => $composableBuilder(
    column: $table.createdSeq,
    builder: (column) => column,
  );
}

class $$ObligationsTableTableTableManager
    extends
        RootTableManager<
          _$HisaabDatabase,
          $ObligationsTableTable,
          ObligationsTableData,
          $$ObligationsTableTableFilterComposer,
          $$ObligationsTableTableOrderingComposer,
          $$ObligationsTableTableAnnotationComposer,
          $$ObligationsTableTableCreateCompanionBuilder,
          $$ObligationsTableTableUpdateCompanionBuilder,
          (
            ObligationsTableData,
            BaseReferences<
              _$HisaabDatabase,
              $ObligationsTableTable,
              ObligationsTableData
            >,
          ),
          ObligationsTableData,
          PrefetchHooks Function()
        > {
  $$ObligationsTableTableTableManager(
    _$HisaabDatabase db,
    $ObligationsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ObligationsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ObligationsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ObligationsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> personId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> direction = const Value.absent(),
                Value<String> origin = const Value.absent(),
                Value<BigInt> originalMinor = const Value.absent(),
                Value<BigInt> remainingMinor = const Value.absent(),
                Value<String> createdDate = const Value.absent(),
                Value<String?> dueDate = const Value.absent(),
                Value<String?> defaultCategoryId = const Value.absent(),
                Value<bool> archived = const Value.absent(),
                Value<int> revision = const Value.absent(),
                Value<int> createdSeq = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ObligationsTableCompanion(
                id: id,
                personId: personId,
                title: title,
                direction: direction,
                origin: origin,
                originalMinor: originalMinor,
                remainingMinor: remainingMinor,
                createdDate: createdDate,
                dueDate: dueDate,
                defaultCategoryId: defaultCategoryId,
                archived: archived,
                revision: revision,
                createdSeq: createdSeq,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> personId = const Value.absent(),
                required String title,
                required String direction,
                required String origin,
                required BigInt originalMinor,
                required BigInt remainingMinor,
                required String createdDate,
                Value<String?> dueDate = const Value.absent(),
                Value<String?> defaultCategoryId = const Value.absent(),
                Value<bool> archived = const Value.absent(),
                Value<int> revision = const Value.absent(),
                Value<int> createdSeq = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ObligationsTableCompanion.insert(
                id: id,
                personId: personId,
                title: title,
                direction: direction,
                origin: origin,
                originalMinor: originalMinor,
                remainingMinor: remainingMinor,
                createdDate: createdDate,
                dueDate: dueDate,
                defaultCategoryId: defaultCategoryId,
                archived: archived,
                revision: revision,
                createdSeq: createdSeq,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ObligationsTableTable, ObligationsTableData>(
                    table,
                  ),
                  BaseReferences<
                    _$HisaabDatabase,
                    $ObligationsTableTable,
                    ObligationsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ObligationsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$HisaabDatabase,
      $ObligationsTableTable,
      ObligationsTableData,
      $$ObligationsTableTableFilterComposer,
      $$ObligationsTableTableOrderingComposer,
      $$ObligationsTableTableAnnotationComposer,
      $$ObligationsTableTableCreateCompanionBuilder,
      $$ObligationsTableTableUpdateCompanionBuilder,
      (
        ObligationsTableData,
        BaseReferences<
          _$HisaabDatabase,
          $ObligationsTableTable,
          ObligationsTableData
        >,
      ),
      ObligationsTableData,
      PrefetchHooks Function()
    >;
typedef $$CategoriesTableTableCreateCompanionBuilder =
    CategoriesTableCompanion Function({
      required String id,
      required String name,
      required String iconKey,
      required String colorHex,
      Value<bool> isDefault,
      Value<bool> archived,
      Value<int> revision,
      Value<int> rowid,
    });
typedef $$CategoriesTableTableUpdateCompanionBuilder =
    CategoriesTableCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> iconKey,
      Value<String> colorHex,
      Value<bool> isDefault,
      Value<bool> archived,
      Value<int> revision,
      Value<int> rowid,
    });

class $$CategoriesTableTableFilterComposer
    extends Composer<_$HisaabDatabase, $CategoriesTableTable> {
  $$CategoriesTableTableFilterComposer({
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

  ColumnFilters<String> get iconKey => $composableBuilder(
    column: $table.iconKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get colorHex => $composableBuilder(
    column: $table.colorHex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDefault => $composableBuilder(
    column: $table.isDefault,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get archived => $composableBuilder(
    column: $table.archived,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CategoriesTableTableOrderingComposer
    extends Composer<_$HisaabDatabase, $CategoriesTableTable> {
  $$CategoriesTableTableOrderingComposer({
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

  ColumnOrderings<String> get iconKey => $composableBuilder(
    column: $table.iconKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get colorHex => $composableBuilder(
    column: $table.colorHex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDefault => $composableBuilder(
    column: $table.isDefault,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get archived => $composableBuilder(
    column: $table.archived,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CategoriesTableTableAnnotationComposer
    extends Composer<_$HisaabDatabase, $CategoriesTableTable> {
  $$CategoriesTableTableAnnotationComposer({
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

  GeneratedColumn<String> get iconKey =>
      $composableBuilder(column: $table.iconKey, builder: (column) => column);

  GeneratedColumn<String> get colorHex =>
      $composableBuilder(column: $table.colorHex, builder: (column) => column);

  GeneratedColumn<bool> get isDefault =>
      $composableBuilder(column: $table.isDefault, builder: (column) => column);

  GeneratedColumn<bool> get archived =>
      $composableBuilder(column: $table.archived, builder: (column) => column);

  GeneratedColumn<int> get revision =>
      $composableBuilder(column: $table.revision, builder: (column) => column);
}

class $$CategoriesTableTableTableManager
    extends
        RootTableManager<
          _$HisaabDatabase,
          $CategoriesTableTable,
          CategoriesTableData,
          $$CategoriesTableTableFilterComposer,
          $$CategoriesTableTableOrderingComposer,
          $$CategoriesTableTableAnnotationComposer,
          $$CategoriesTableTableCreateCompanionBuilder,
          $$CategoriesTableTableUpdateCompanionBuilder,
          (
            CategoriesTableData,
            BaseReferences<
              _$HisaabDatabase,
              $CategoriesTableTable,
              CategoriesTableData
            >,
          ),
          CategoriesTableData,
          PrefetchHooks Function()
        > {
  $$CategoriesTableTableTableManager(
    _$HisaabDatabase db,
    $CategoriesTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CategoriesTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CategoriesTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CategoriesTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> iconKey = const Value.absent(),
                Value<String> colorHex = const Value.absent(),
                Value<bool> isDefault = const Value.absent(),
                Value<bool> archived = const Value.absent(),
                Value<int> revision = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategoriesTableCompanion(
                id: id,
                name: name,
                iconKey: iconKey,
                colorHex: colorHex,
                isDefault: isDefault,
                archived: archived,
                revision: revision,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String iconKey,
                required String colorHex,
                Value<bool> isDefault = const Value.absent(),
                Value<bool> archived = const Value.absent(),
                Value<int> revision = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategoriesTableCompanion.insert(
                id: id,
                name: name,
                iconKey: iconKey,
                colorHex: colorHex,
                isDefault: isDefault,
                archived: archived,
                revision: revision,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CategoriesTableTable, CategoriesTableData>(
                    table,
                  ),
                  BaseReferences<
                    _$HisaabDatabase,
                    $CategoriesTableTable,
                    CategoriesTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CategoriesTableTableProcessedTableManager =
    ProcessedTableManager<
      _$HisaabDatabase,
      $CategoriesTableTable,
      CategoriesTableData,
      $$CategoriesTableTableFilterComposer,
      $$CategoriesTableTableOrderingComposer,
      $$CategoriesTableTableAnnotationComposer,
      $$CategoriesTableTableCreateCompanionBuilder,
      $$CategoriesTableTableUpdateCompanionBuilder,
      (
        CategoriesTableData,
        BaseReferences<
          _$HisaabDatabase,
          $CategoriesTableTable,
          CategoriesTableData
        >,
      ),
      CategoriesTableData,
      PrefetchHooks Function()
    >;
typedef $$BudgetRulesTableTableCreateCompanionBuilder =
    BudgetRulesTableCompanion Function({
      required String id,
      required String categoryId,
      required String effectiveMonth,
      required BigInt limitMinor,
      required bool isSingleMonthOverride,
      Value<int> revision,
      Value<int> rowid,
    });
typedef $$BudgetRulesTableTableUpdateCompanionBuilder =
    BudgetRulesTableCompanion Function({
      Value<String> id,
      Value<String> categoryId,
      Value<String> effectiveMonth,
      Value<BigInt> limitMinor,
      Value<bool> isSingleMonthOverride,
      Value<int> revision,
      Value<int> rowid,
    });

class $$BudgetRulesTableTableFilterComposer
    extends Composer<_$HisaabDatabase, $BudgetRulesTableTable> {
  $$BudgetRulesTableTableFilterComposer({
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

  ColumnFilters<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get effectiveMonth => $composableBuilder(
    column: $table.effectiveMonth,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<BigInt> get limitMinor => $composableBuilder(
    column: $table.limitMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isSingleMonthOverride => $composableBuilder(
    column: $table.isSingleMonthOverride,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BudgetRulesTableTableOrderingComposer
    extends Composer<_$HisaabDatabase, $BudgetRulesTableTable> {
  $$BudgetRulesTableTableOrderingComposer({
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

  ColumnOrderings<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get effectiveMonth => $composableBuilder(
    column: $table.effectiveMonth,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<BigInt> get limitMinor => $composableBuilder(
    column: $table.limitMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isSingleMonthOverride => $composableBuilder(
    column: $table.isSingleMonthOverride,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BudgetRulesTableTableAnnotationComposer
    extends Composer<_$HisaabDatabase, $BudgetRulesTableTable> {
  $$BudgetRulesTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get effectiveMonth => $composableBuilder(
    column: $table.effectiveMonth,
    builder: (column) => column,
  );

  GeneratedColumn<BigInt> get limitMinor => $composableBuilder(
    column: $table.limitMinor,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isSingleMonthOverride => $composableBuilder(
    column: $table.isSingleMonthOverride,
    builder: (column) => column,
  );

  GeneratedColumn<int> get revision =>
      $composableBuilder(column: $table.revision, builder: (column) => column);
}

class $$BudgetRulesTableTableTableManager
    extends
        RootTableManager<
          _$HisaabDatabase,
          $BudgetRulesTableTable,
          BudgetRulesTableData,
          $$BudgetRulesTableTableFilterComposer,
          $$BudgetRulesTableTableOrderingComposer,
          $$BudgetRulesTableTableAnnotationComposer,
          $$BudgetRulesTableTableCreateCompanionBuilder,
          $$BudgetRulesTableTableUpdateCompanionBuilder,
          (
            BudgetRulesTableData,
            BaseReferences<
              _$HisaabDatabase,
              $BudgetRulesTableTable,
              BudgetRulesTableData
            >,
          ),
          BudgetRulesTableData,
          PrefetchHooks Function()
        > {
  $$BudgetRulesTableTableTableManager(
    _$HisaabDatabase db,
    $BudgetRulesTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BudgetRulesTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BudgetRulesTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BudgetRulesTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> categoryId = const Value.absent(),
                Value<String> effectiveMonth = const Value.absent(),
                Value<BigInt> limitMinor = const Value.absent(),
                Value<bool> isSingleMonthOverride = const Value.absent(),
                Value<int> revision = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BudgetRulesTableCompanion(
                id: id,
                categoryId: categoryId,
                effectiveMonth: effectiveMonth,
                limitMinor: limitMinor,
                isSingleMonthOverride: isSingleMonthOverride,
                revision: revision,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String categoryId,
                required String effectiveMonth,
                required BigInt limitMinor,
                required bool isSingleMonthOverride,
                Value<int> revision = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BudgetRulesTableCompanion.insert(
                id: id,
                categoryId: categoryId,
                effectiveMonth: effectiveMonth,
                limitMinor: limitMinor,
                isSingleMonthOverride: isSingleMonthOverride,
                revision: revision,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BudgetRulesTableTable, BudgetRulesTableData>(
                    table,
                  ),
                  BaseReferences<
                    _$HisaabDatabase,
                    $BudgetRulesTableTable,
                    BudgetRulesTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BudgetRulesTableTableProcessedTableManager =
    ProcessedTableManager<
      _$HisaabDatabase,
      $BudgetRulesTableTable,
      BudgetRulesTableData,
      $$BudgetRulesTableTableFilterComposer,
      $$BudgetRulesTableTableOrderingComposer,
      $$BudgetRulesTableTableAnnotationComposer,
      $$BudgetRulesTableTableCreateCompanionBuilder,
      $$BudgetRulesTableTableUpdateCompanionBuilder,
      (
        BudgetRulesTableData,
        BaseReferences<
          _$HisaabDatabase,
          $BudgetRulesTableTable,
          BudgetRulesTableData
        >,
      ),
      BudgetRulesTableData,
      PrefetchHooks Function()
    >;
typedef $$BudgetAlertsSentTableTableCreateCompanionBuilder =
    BudgetAlertsSentTableCompanion Function({
      required String dedupKey,
      required String categoryId,
      required String monthKey,
      required String level,
      Value<int> rowid,
    });
typedef $$BudgetAlertsSentTableTableUpdateCompanionBuilder =
    BudgetAlertsSentTableCompanion Function({
      Value<String> dedupKey,
      Value<String> categoryId,
      Value<String> monthKey,
      Value<String> level,
      Value<int> rowid,
    });

class $$BudgetAlertsSentTableTableFilterComposer
    extends Composer<_$HisaabDatabase, $BudgetAlertsSentTableTable> {
  $$BudgetAlertsSentTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get dedupKey => $composableBuilder(
    column: $table.dedupKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get monthKey => $composableBuilder(
    column: $table.monthKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get level => $composableBuilder(
    column: $table.level,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BudgetAlertsSentTableTableOrderingComposer
    extends Composer<_$HisaabDatabase, $BudgetAlertsSentTableTable> {
  $$BudgetAlertsSentTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get dedupKey => $composableBuilder(
    column: $table.dedupKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get monthKey => $composableBuilder(
    column: $table.monthKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get level => $composableBuilder(
    column: $table.level,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BudgetAlertsSentTableTableAnnotationComposer
    extends Composer<_$HisaabDatabase, $BudgetAlertsSentTableTable> {
  $$BudgetAlertsSentTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get dedupKey =>
      $composableBuilder(column: $table.dedupKey, builder: (column) => column);

  GeneratedColumn<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get monthKey =>
      $composableBuilder(column: $table.monthKey, builder: (column) => column);

  GeneratedColumn<String> get level =>
      $composableBuilder(column: $table.level, builder: (column) => column);
}

class $$BudgetAlertsSentTableTableTableManager
    extends
        RootTableManager<
          _$HisaabDatabase,
          $BudgetAlertsSentTableTable,
          BudgetAlertsSentTableData,
          $$BudgetAlertsSentTableTableFilterComposer,
          $$BudgetAlertsSentTableTableOrderingComposer,
          $$BudgetAlertsSentTableTableAnnotationComposer,
          $$BudgetAlertsSentTableTableCreateCompanionBuilder,
          $$BudgetAlertsSentTableTableUpdateCompanionBuilder,
          (
            BudgetAlertsSentTableData,
            BaseReferences<
              _$HisaabDatabase,
              $BudgetAlertsSentTableTable,
              BudgetAlertsSentTableData
            >,
          ),
          BudgetAlertsSentTableData,
          PrefetchHooks Function()
        > {
  $$BudgetAlertsSentTableTableTableManager(
    _$HisaabDatabase db,
    $BudgetAlertsSentTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BudgetAlertsSentTableTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$BudgetAlertsSentTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$BudgetAlertsSentTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> dedupKey = const Value.absent(),
                Value<String> categoryId = const Value.absent(),
                Value<String> monthKey = const Value.absent(),
                Value<String> level = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BudgetAlertsSentTableCompanion(
                dedupKey: dedupKey,
                categoryId: categoryId,
                monthKey: monthKey,
                level: level,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String dedupKey,
                required String categoryId,
                required String monthKey,
                required String level,
                Value<int> rowid = const Value.absent(),
              }) => BudgetAlertsSentTableCompanion.insert(
                dedupKey: dedupKey,
                categoryId: categoryId,
                monthKey: monthKey,
                level: level,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $BudgetAlertsSentTableTable,
                    BudgetAlertsSentTableData
                  >(table),
                  BaseReferences<
                    _$HisaabDatabase,
                    $BudgetAlertsSentTableTable,
                    BudgetAlertsSentTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BudgetAlertsSentTableTableProcessedTableManager =
    ProcessedTableManager<
      _$HisaabDatabase,
      $BudgetAlertsSentTableTable,
      BudgetAlertsSentTableData,
      $$BudgetAlertsSentTableTableFilterComposer,
      $$BudgetAlertsSentTableTableOrderingComposer,
      $$BudgetAlertsSentTableTableAnnotationComposer,
      $$BudgetAlertsSentTableTableCreateCompanionBuilder,
      $$BudgetAlertsSentTableTableUpdateCompanionBuilder,
      (
        BudgetAlertsSentTableData,
        BaseReferences<
          _$HisaabDatabase,
          $BudgetAlertsSentTableTable,
          BudgetAlertsSentTableData
        >,
      ),
      BudgetAlertsSentTableData,
      PrefetchHooks Function()
    >;
typedef $$LedgerEntriesTableTableCreateCompanionBuilder =
    LedgerEntriesTableCompanion Function({
      required String id,
      required String opId,
      required String kind,
      required String effectiveDate,
      required BigInt amountMinor,
      Value<String?> accountId,
      Value<String?> counterAccountId,
      Value<String?> personId,
      Value<String?> categoryId,
      Value<String?> obligationId,
      Value<String?> excessObligationId,
      Value<String> allocationsJson,
      Value<BigInt?> ownCostMinor,
      Value<BigInt?> recoverableMinor,
      Value<BigInt?> netWorthDeltaMinor,
      Value<String> note,
      Value<String?> reversedEntryId,
      Value<bool> isReversed,
      Value<String> syncStatus,
      required int seq,
      Value<int> rowid,
    });
typedef $$LedgerEntriesTableTableUpdateCompanionBuilder =
    LedgerEntriesTableCompanion Function({
      Value<String> id,
      Value<String> opId,
      Value<String> kind,
      Value<String> effectiveDate,
      Value<BigInt> amountMinor,
      Value<String?> accountId,
      Value<String?> counterAccountId,
      Value<String?> personId,
      Value<String?> categoryId,
      Value<String?> obligationId,
      Value<String?> excessObligationId,
      Value<String> allocationsJson,
      Value<BigInt?> ownCostMinor,
      Value<BigInt?> recoverableMinor,
      Value<BigInt?> netWorthDeltaMinor,
      Value<String> note,
      Value<String?> reversedEntryId,
      Value<bool> isReversed,
      Value<String> syncStatus,
      Value<int> seq,
      Value<int> rowid,
    });

class $$LedgerEntriesTableTableFilterComposer
    extends Composer<_$HisaabDatabase, $LedgerEntriesTableTable> {
  $$LedgerEntriesTableTableFilterComposer({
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

  ColumnFilters<String> get opId => $composableBuilder(
    column: $table.opId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get effectiveDate => $composableBuilder(
    column: $table.effectiveDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<BigInt> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get accountId => $composableBuilder(
    column: $table.accountId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get counterAccountId => $composableBuilder(
    column: $table.counterAccountId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get personId => $composableBuilder(
    column: $table.personId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get obligationId => $composableBuilder(
    column: $table.obligationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get excessObligationId => $composableBuilder(
    column: $table.excessObligationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get allocationsJson => $composableBuilder(
    column: $table.allocationsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<BigInt> get ownCostMinor => $composableBuilder(
    column: $table.ownCostMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<BigInt> get recoverableMinor => $composableBuilder(
    column: $table.recoverableMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<BigInt> get netWorthDeltaMinor => $composableBuilder(
    column: $table.netWorthDeltaMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reversedEntryId => $composableBuilder(
    column: $table.reversedEntryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isReversed => $composableBuilder(
    column: $table.isReversed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LedgerEntriesTableTableOrderingComposer
    extends Composer<_$HisaabDatabase, $LedgerEntriesTableTable> {
  $$LedgerEntriesTableTableOrderingComposer({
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

  ColumnOrderings<String> get opId => $composableBuilder(
    column: $table.opId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get effectiveDate => $composableBuilder(
    column: $table.effectiveDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<BigInt> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get accountId => $composableBuilder(
    column: $table.accountId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get counterAccountId => $composableBuilder(
    column: $table.counterAccountId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get personId => $composableBuilder(
    column: $table.personId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get obligationId => $composableBuilder(
    column: $table.obligationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get excessObligationId => $composableBuilder(
    column: $table.excessObligationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get allocationsJson => $composableBuilder(
    column: $table.allocationsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<BigInt> get ownCostMinor => $composableBuilder(
    column: $table.ownCostMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<BigInt> get recoverableMinor => $composableBuilder(
    column: $table.recoverableMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<BigInt> get netWorthDeltaMinor => $composableBuilder(
    column: $table.netWorthDeltaMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reversedEntryId => $composableBuilder(
    column: $table.reversedEntryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isReversed => $composableBuilder(
    column: $table.isReversed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LedgerEntriesTableTableAnnotationComposer
    extends Composer<_$HisaabDatabase, $LedgerEntriesTableTable> {
  $$LedgerEntriesTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get opId =>
      $composableBuilder(column: $table.opId, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get effectiveDate => $composableBuilder(
    column: $table.effectiveDate,
    builder: (column) => column,
  );

  GeneratedColumn<BigInt> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => column,
  );

  GeneratedColumn<String> get accountId =>
      $composableBuilder(column: $table.accountId, builder: (column) => column);

  GeneratedColumn<String> get counterAccountId => $composableBuilder(
    column: $table.counterAccountId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get personId =>
      $composableBuilder(column: $table.personId, builder: (column) => column);

  GeneratedColumn<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get obligationId => $composableBuilder(
    column: $table.obligationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get excessObligationId => $composableBuilder(
    column: $table.excessObligationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get allocationsJson => $composableBuilder(
    column: $table.allocationsJson,
    builder: (column) => column,
  );

  GeneratedColumn<BigInt> get ownCostMinor => $composableBuilder(
    column: $table.ownCostMinor,
    builder: (column) => column,
  );

  GeneratedColumn<BigInt> get recoverableMinor => $composableBuilder(
    column: $table.recoverableMinor,
    builder: (column) => column,
  );

  GeneratedColumn<BigInt> get netWorthDeltaMinor => $composableBuilder(
    column: $table.netWorthDeltaMinor,
    builder: (column) => column,
  );

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<String> get reversedEntryId => $composableBuilder(
    column: $table.reversedEntryId,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isReversed => $composableBuilder(
    column: $table.isReversed,
    builder: (column) => column,
  );

  GeneratedColumn<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => column,
  );

  GeneratedColumn<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => column);
}

class $$LedgerEntriesTableTableTableManager
    extends
        RootTableManager<
          _$HisaabDatabase,
          $LedgerEntriesTableTable,
          LedgerEntriesTableData,
          $$LedgerEntriesTableTableFilterComposer,
          $$LedgerEntriesTableTableOrderingComposer,
          $$LedgerEntriesTableTableAnnotationComposer,
          $$LedgerEntriesTableTableCreateCompanionBuilder,
          $$LedgerEntriesTableTableUpdateCompanionBuilder,
          (
            LedgerEntriesTableData,
            BaseReferences<
              _$HisaabDatabase,
              $LedgerEntriesTableTable,
              LedgerEntriesTableData
            >,
          ),
          LedgerEntriesTableData,
          PrefetchHooks Function()
        > {
  $$LedgerEntriesTableTableTableManager(
    _$HisaabDatabase db,
    $LedgerEntriesTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LedgerEntriesTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LedgerEntriesTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LedgerEntriesTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> opId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> effectiveDate = const Value.absent(),
                Value<BigInt> amountMinor = const Value.absent(),
                Value<String?> accountId = const Value.absent(),
                Value<String?> counterAccountId = const Value.absent(),
                Value<String?> personId = const Value.absent(),
                Value<String?> categoryId = const Value.absent(),
                Value<String?> obligationId = const Value.absent(),
                Value<String?> excessObligationId = const Value.absent(),
                Value<String> allocationsJson = const Value.absent(),
                Value<BigInt?> ownCostMinor = const Value.absent(),
                Value<BigInt?> recoverableMinor = const Value.absent(),
                Value<BigInt?> netWorthDeltaMinor = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<String?> reversedEntryId = const Value.absent(),
                Value<bool> isReversed = const Value.absent(),
                Value<String> syncStatus = const Value.absent(),
                Value<int> seq = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LedgerEntriesTableCompanion(
                id: id,
                opId: opId,
                kind: kind,
                effectiveDate: effectiveDate,
                amountMinor: amountMinor,
                accountId: accountId,
                counterAccountId: counterAccountId,
                personId: personId,
                categoryId: categoryId,
                obligationId: obligationId,
                excessObligationId: excessObligationId,
                allocationsJson: allocationsJson,
                ownCostMinor: ownCostMinor,
                recoverableMinor: recoverableMinor,
                netWorthDeltaMinor: netWorthDeltaMinor,
                note: note,
                reversedEntryId: reversedEntryId,
                isReversed: isReversed,
                syncStatus: syncStatus,
                seq: seq,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String opId,
                required String kind,
                required String effectiveDate,
                required BigInt amountMinor,
                Value<String?> accountId = const Value.absent(),
                Value<String?> counterAccountId = const Value.absent(),
                Value<String?> personId = const Value.absent(),
                Value<String?> categoryId = const Value.absent(),
                Value<String?> obligationId = const Value.absent(),
                Value<String?> excessObligationId = const Value.absent(),
                Value<String> allocationsJson = const Value.absent(),
                Value<BigInt?> ownCostMinor = const Value.absent(),
                Value<BigInt?> recoverableMinor = const Value.absent(),
                Value<BigInt?> netWorthDeltaMinor = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<String?> reversedEntryId = const Value.absent(),
                Value<bool> isReversed = const Value.absent(),
                Value<String> syncStatus = const Value.absent(),
                required int seq,
                Value<int> rowid = const Value.absent(),
              }) => LedgerEntriesTableCompanion.insert(
                id: id,
                opId: opId,
                kind: kind,
                effectiveDate: effectiveDate,
                amountMinor: amountMinor,
                accountId: accountId,
                counterAccountId: counterAccountId,
                personId: personId,
                categoryId: categoryId,
                obligationId: obligationId,
                excessObligationId: excessObligationId,
                allocationsJson: allocationsJson,
                ownCostMinor: ownCostMinor,
                recoverableMinor: recoverableMinor,
                netWorthDeltaMinor: netWorthDeltaMinor,
                note: note,
                reversedEntryId: reversedEntryId,
                isReversed: isReversed,
                syncStatus: syncStatus,
                seq: seq,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LedgerEntriesTableTable, LedgerEntriesTableData>(
                    table,
                  ),
                  BaseReferences<
                    _$HisaabDatabase,
                    $LedgerEntriesTableTable,
                    LedgerEntriesTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LedgerEntriesTableTableProcessedTableManager =
    ProcessedTableManager<
      _$HisaabDatabase,
      $LedgerEntriesTableTable,
      LedgerEntriesTableData,
      $$LedgerEntriesTableTableFilterComposer,
      $$LedgerEntriesTableTableOrderingComposer,
      $$LedgerEntriesTableTableAnnotationComposer,
      $$LedgerEntriesTableTableCreateCompanionBuilder,
      $$LedgerEntriesTableTableUpdateCompanionBuilder,
      (
        LedgerEntriesTableData,
        BaseReferences<
          _$HisaabDatabase,
          $LedgerEntriesTableTable,
          LedgerEntriesTableData
        >,
      ),
      LedgerEntriesTableData,
      PrefetchHooks Function()
    >;
typedef $$OutboxTableTableCreateCompanionBuilder =
    OutboxTableCompanion Function({
      required String opId,
      required String commandKind,
      required String payloadJson,
      required String payloadHash,
      Value<String> status,
      Value<int> attemptCount,
      Value<String?> lastError,
      required BigInt createdAtMs,
      required BigInt updatedAtMs,
      Value<int> rowid,
    });
typedef $$OutboxTableTableUpdateCompanionBuilder =
    OutboxTableCompanion Function({
      Value<String> opId,
      Value<String> commandKind,
      Value<String> payloadJson,
      Value<String> payloadHash,
      Value<String> status,
      Value<int> attemptCount,
      Value<String?> lastError,
      Value<BigInt> createdAtMs,
      Value<BigInt> updatedAtMs,
      Value<int> rowid,
    });

class $$OutboxTableTableFilterComposer
    extends Composer<_$HisaabDatabase, $OutboxTableTable> {
  $$OutboxTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get opId => $composableBuilder(
    column: $table.opId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get commandKind => $composableBuilder(
    column: $table.commandKind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadHash => $composableBuilder(
    column: $table.payloadHash,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<BigInt> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<BigInt> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OutboxTableTableOrderingComposer
    extends Composer<_$HisaabDatabase, $OutboxTableTable> {
  $$OutboxTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get opId => $composableBuilder(
    column: $table.opId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get commandKind => $composableBuilder(
    column: $table.commandKind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadHash => $composableBuilder(
    column: $table.payloadHash,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<BigInt> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<BigInt> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OutboxTableTableAnnotationComposer
    extends Composer<_$HisaabDatabase, $OutboxTableTable> {
  $$OutboxTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get opId =>
      $composableBuilder(column: $table.opId, builder: (column) => column);

  GeneratedColumn<String> get commandKind => $composableBuilder(
    column: $table.commandKind,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadHash => $composableBuilder(
    column: $table.payloadHash,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);

  GeneratedColumn<BigInt> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<BigInt> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$OutboxTableTableTableManager
    extends
        RootTableManager<
          _$HisaabDatabase,
          $OutboxTableTable,
          OutboxTableData,
          $$OutboxTableTableFilterComposer,
          $$OutboxTableTableOrderingComposer,
          $$OutboxTableTableAnnotationComposer,
          $$OutboxTableTableCreateCompanionBuilder,
          $$OutboxTableTableUpdateCompanionBuilder,
          (
            OutboxTableData,
            BaseReferences<
              _$HisaabDatabase,
              $OutboxTableTable,
              OutboxTableData
            >,
          ),
          OutboxTableData,
          PrefetchHooks Function()
        > {
  $$OutboxTableTableTableManager(_$HisaabDatabase db, $OutboxTableTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OutboxTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OutboxTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OutboxTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> opId = const Value.absent(),
                Value<String> commandKind = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<String> payloadHash = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> attemptCount = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<BigInt> createdAtMs = const Value.absent(),
                Value<BigInt> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OutboxTableCompanion(
                opId: opId,
                commandKind: commandKind,
                payloadJson: payloadJson,
                payloadHash: payloadHash,
                status: status,
                attemptCount: attemptCount,
                lastError: lastError,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String opId,
                required String commandKind,
                required String payloadJson,
                required String payloadHash,
                Value<String> status = const Value.absent(),
                Value<int> attemptCount = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                required BigInt createdAtMs,
                required BigInt updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => OutboxTableCompanion.insert(
                opId: opId,
                commandKind: commandKind,
                payloadJson: payloadJson,
                payloadHash: payloadHash,
                status: status,
                attemptCount: attemptCount,
                lastError: lastError,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OutboxTableTable, OutboxTableData>(table),
                  BaseReferences<
                    _$HisaabDatabase,
                    $OutboxTableTable,
                    OutboxTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OutboxTableTableProcessedTableManager =
    ProcessedTableManager<
      _$HisaabDatabase,
      $OutboxTableTable,
      OutboxTableData,
      $$OutboxTableTableFilterComposer,
      $$OutboxTableTableOrderingComposer,
      $$OutboxTableTableAnnotationComposer,
      $$OutboxTableTableCreateCompanionBuilder,
      $$OutboxTableTableUpdateCompanionBuilder,
      (
        OutboxTableData,
        BaseReferences<_$HisaabDatabase, $OutboxTableTable, OutboxTableData>,
      ),
      OutboxTableData,
      PrefetchHooks Function()
    >;
typedef $$ReviewCandidatesTableTableCreateCompanionBuilder =
    ReviewCandidatesTableCompanion Function({
      required String opId,
      required String reason,
      required String payloadJson,
      required String serverStateJson,
      required BigInt createdAtMs,
      Value<bool> resolved,
      Value<int> rowid,
    });
typedef $$ReviewCandidatesTableTableUpdateCompanionBuilder =
    ReviewCandidatesTableCompanion Function({
      Value<String> opId,
      Value<String> reason,
      Value<String> payloadJson,
      Value<String> serverStateJson,
      Value<BigInt> createdAtMs,
      Value<bool> resolved,
      Value<int> rowid,
    });

class $$ReviewCandidatesTableTableFilterComposer
    extends Composer<_$HisaabDatabase, $ReviewCandidatesTableTable> {
  $$ReviewCandidatesTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get opId => $composableBuilder(
    column: $table.opId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverStateJson => $composableBuilder(
    column: $table.serverStateJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<BigInt> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get resolved => $composableBuilder(
    column: $table.resolved,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReviewCandidatesTableTableOrderingComposer
    extends Composer<_$HisaabDatabase, $ReviewCandidatesTableTable> {
  $$ReviewCandidatesTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get opId => $composableBuilder(
    column: $table.opId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverStateJson => $composableBuilder(
    column: $table.serverStateJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<BigInt> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get resolved => $composableBuilder(
    column: $table.resolved,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReviewCandidatesTableTableAnnotationComposer
    extends Composer<_$HisaabDatabase, $ReviewCandidatesTableTable> {
  $$ReviewCandidatesTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get opId =>
      $composableBuilder(column: $table.opId, builder: (column) => column);

  GeneratedColumn<String> get reason =>
      $composableBuilder(column: $table.reason, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get serverStateJson => $composableBuilder(
    column: $table.serverStateJson,
    builder: (column) => column,
  );

  GeneratedColumn<BigInt> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get resolved =>
      $composableBuilder(column: $table.resolved, builder: (column) => column);
}

class $$ReviewCandidatesTableTableTableManager
    extends
        RootTableManager<
          _$HisaabDatabase,
          $ReviewCandidatesTableTable,
          ReviewCandidatesTableData,
          $$ReviewCandidatesTableTableFilterComposer,
          $$ReviewCandidatesTableTableOrderingComposer,
          $$ReviewCandidatesTableTableAnnotationComposer,
          $$ReviewCandidatesTableTableCreateCompanionBuilder,
          $$ReviewCandidatesTableTableUpdateCompanionBuilder,
          (
            ReviewCandidatesTableData,
            BaseReferences<
              _$HisaabDatabase,
              $ReviewCandidatesTableTable,
              ReviewCandidatesTableData
            >,
          ),
          ReviewCandidatesTableData,
          PrefetchHooks Function()
        > {
  $$ReviewCandidatesTableTableTableManager(
    _$HisaabDatabase db,
    $ReviewCandidatesTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReviewCandidatesTableTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$ReviewCandidatesTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$ReviewCandidatesTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> opId = const Value.absent(),
                Value<String> reason = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<String> serverStateJson = const Value.absent(),
                Value<BigInt> createdAtMs = const Value.absent(),
                Value<bool> resolved = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReviewCandidatesTableCompanion(
                opId: opId,
                reason: reason,
                payloadJson: payloadJson,
                serverStateJson: serverStateJson,
                createdAtMs: createdAtMs,
                resolved: resolved,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String opId,
                required String reason,
                required String payloadJson,
                required String serverStateJson,
                required BigInt createdAtMs,
                Value<bool> resolved = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReviewCandidatesTableCompanion.insert(
                opId: opId,
                reason: reason,
                payloadJson: payloadJson,
                serverStateJson: serverStateJson,
                createdAtMs: createdAtMs,
                resolved: resolved,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $ReviewCandidatesTableTable,
                    ReviewCandidatesTableData
                  >(table),
                  BaseReferences<
                    _$HisaabDatabase,
                    $ReviewCandidatesTableTable,
                    ReviewCandidatesTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReviewCandidatesTableTableProcessedTableManager =
    ProcessedTableManager<
      _$HisaabDatabase,
      $ReviewCandidatesTableTable,
      ReviewCandidatesTableData,
      $$ReviewCandidatesTableTableFilterComposer,
      $$ReviewCandidatesTableTableOrderingComposer,
      $$ReviewCandidatesTableTableAnnotationComposer,
      $$ReviewCandidatesTableTableCreateCompanionBuilder,
      $$ReviewCandidatesTableTableUpdateCompanionBuilder,
      (
        ReviewCandidatesTableData,
        BaseReferences<
          _$HisaabDatabase,
          $ReviewCandidatesTableTable,
          ReviewCandidatesTableData
        >,
      ),
      ReviewCandidatesTableData,
      PrefetchHooks Function()
    >;
typedef $$RemindersTableTableCreateCompanionBuilder =
    RemindersTableCompanion Function({
      required String id,
      required String obligationId,
      required String remindAtIso,
      Value<bool> enabled,
      Value<bool> showDetailsOnLockScreen,
      Value<int> rowid,
    });
typedef $$RemindersTableTableUpdateCompanionBuilder =
    RemindersTableCompanion Function({
      Value<String> id,
      Value<String> obligationId,
      Value<String> remindAtIso,
      Value<bool> enabled,
      Value<bool> showDetailsOnLockScreen,
      Value<int> rowid,
    });

class $$RemindersTableTableFilterComposer
    extends Composer<_$HisaabDatabase, $RemindersTableTable> {
  $$RemindersTableTableFilterComposer({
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

  ColumnFilters<String> get obligationId => $composableBuilder(
    column: $table.obligationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get remindAtIso => $composableBuilder(
    column: $table.remindAtIso,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get showDetailsOnLockScreen => $composableBuilder(
    column: $table.showDetailsOnLockScreen,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RemindersTableTableOrderingComposer
    extends Composer<_$HisaabDatabase, $RemindersTableTable> {
  $$RemindersTableTableOrderingComposer({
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

  ColumnOrderings<String> get obligationId => $composableBuilder(
    column: $table.obligationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get remindAtIso => $composableBuilder(
    column: $table.remindAtIso,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get showDetailsOnLockScreen => $composableBuilder(
    column: $table.showDetailsOnLockScreen,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RemindersTableTableAnnotationComposer
    extends Composer<_$HisaabDatabase, $RemindersTableTable> {
  $$RemindersTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get obligationId => $composableBuilder(
    column: $table.obligationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get remindAtIso => $composableBuilder(
    column: $table.remindAtIso,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<bool> get showDetailsOnLockScreen => $composableBuilder(
    column: $table.showDetailsOnLockScreen,
    builder: (column) => column,
  );
}

class $$RemindersTableTableTableManager
    extends
        RootTableManager<
          _$HisaabDatabase,
          $RemindersTableTable,
          RemindersTableData,
          $$RemindersTableTableFilterComposer,
          $$RemindersTableTableOrderingComposer,
          $$RemindersTableTableAnnotationComposer,
          $$RemindersTableTableCreateCompanionBuilder,
          $$RemindersTableTableUpdateCompanionBuilder,
          (
            RemindersTableData,
            BaseReferences<
              _$HisaabDatabase,
              $RemindersTableTable,
              RemindersTableData
            >,
          ),
          RemindersTableData,
          PrefetchHooks Function()
        > {
  $$RemindersTableTableTableManager(
    _$HisaabDatabase db,
    $RemindersTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RemindersTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RemindersTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RemindersTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> obligationId = const Value.absent(),
                Value<String> remindAtIso = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<bool> showDetailsOnLockScreen = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RemindersTableCompanion(
                id: id,
                obligationId: obligationId,
                remindAtIso: remindAtIso,
                enabled: enabled,
                showDetailsOnLockScreen: showDetailsOnLockScreen,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String obligationId,
                required String remindAtIso,
                Value<bool> enabled = const Value.absent(),
                Value<bool> showDetailsOnLockScreen = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RemindersTableCompanion.insert(
                id: id,
                obligationId: obligationId,
                remindAtIso: remindAtIso,
                enabled: enabled,
                showDetailsOnLockScreen: showDetailsOnLockScreen,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RemindersTableTable, RemindersTableData>(table),
                  BaseReferences<
                    _$HisaabDatabase,
                    $RemindersTableTable,
                    RemindersTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RemindersTableTableProcessedTableManager =
    ProcessedTableManager<
      _$HisaabDatabase,
      $RemindersTableTable,
      RemindersTableData,
      $$RemindersTableTableFilterComposer,
      $$RemindersTableTableOrderingComposer,
      $$RemindersTableTableAnnotationComposer,
      $$RemindersTableTableCreateCompanionBuilder,
      $$RemindersTableTableUpdateCompanionBuilder,
      (
        RemindersTableData,
        BaseReferences<
          _$HisaabDatabase,
          $RemindersTableTable,
          RemindersTableData
        >,
      ),
      RemindersTableData,
      PrefetchHooks Function()
    >;

class $HisaabDatabaseManager {
  final _$HisaabDatabase _db;
  $HisaabDatabaseManager(this._db);
  $$VaultMetaTableTableTableManager get vaultMetaTable =>
      $$VaultMetaTableTableTableManager(_db, _db.vaultMetaTable);
  $$AccountsTableTableTableManager get accountsTable =>
      $$AccountsTableTableTableManager(_db, _db.accountsTable);
  $$PeopleTableTableTableManager get peopleTable =>
      $$PeopleTableTableTableManager(_db, _db.peopleTable);
  $$ObligationsTableTableTableManager get obligationsTable =>
      $$ObligationsTableTableTableManager(_db, _db.obligationsTable);
  $$CategoriesTableTableTableManager get categoriesTable =>
      $$CategoriesTableTableTableManager(_db, _db.categoriesTable);
  $$BudgetRulesTableTableTableManager get budgetRulesTable =>
      $$BudgetRulesTableTableTableManager(_db, _db.budgetRulesTable);
  $$BudgetAlertsSentTableTableTableManager get budgetAlertsSentTable =>
      $$BudgetAlertsSentTableTableTableManager(_db, _db.budgetAlertsSentTable);
  $$LedgerEntriesTableTableTableManager get ledgerEntriesTable =>
      $$LedgerEntriesTableTableTableManager(_db, _db.ledgerEntriesTable);
  $$OutboxTableTableTableManager get outboxTable =>
      $$OutboxTableTableTableManager(_db, _db.outboxTable);
  $$ReviewCandidatesTableTableTableManager get reviewCandidatesTable =>
      $$ReviewCandidatesTableTableTableManager(_db, _db.reviewCandidatesTable);
  $$RemindersTableTableTableManager get remindersTable =>
      $$RemindersTableTableTableManager(_db, _db.remindersTable);
}
