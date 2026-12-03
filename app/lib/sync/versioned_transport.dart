import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../data/local_database.dart';
import '../data/portable_backup.dart';
import '../domain/ledger_codec.dart';
import '../domain/ledger_engine.dart';
import 'canonical_sync.dart';

const _collections = [
  'accounts',
  'people',
  'categories',
  'obligations',
  'budgets',
  'entries',
];
final _tag = RegExp(r'^[a-f0-9]{64}$');
final _photo = RegExp(r'^hisaab-photo-v1:[a-f0-9]{64}$');
const _maxCacheBytes = 12 * 1024 * 1024;
String _checksum(Map<String, dynamic> value) =>
    HisaabDatabase.commandPayloadHash('wire-cache-v2', value);
Map<String, dynamic> _copy(Map<String, dynamic> value) =>
    jsonDecode(jsonEncode(value)) as Map<String, dynamic>;

class _Cache {
  _Cache(
    this.owner,
    this.epoch,
    this.cursor,
    this.tag,
    this.state,
    this.assets,
  );
  final String owner, cursor, tag;
  final int epoch;
  final Map<String, dynamic> state;
  final Map<String, String> assets;
  Map<String, dynamic> get body => {
    'owner': owner,
    'epoch': epoch,
    'cursor': cursor,
    'tag': tag,
    'state': state,
    'assets': assets,
  };
}

class _MissingAssets implements Exception {}

class _Deleted implements Exception {
  _Deleted(this.response);
  final Map<String, dynamic> response;
}

/// Version 2 is an owner-bound transport optimization. The local ledger/outbox
/// and portable/service backups retain complete inline photos and exact money.
/// Cache entries live only in this vault's encrypted SQLite, not preferences,
/// public image URLs or a shared process-wide owner cache.
class VersionedCanonicalTransport
    implements CanonicalTransport, CanonicalProjectionCache {
  VersionedCanonicalTransport({
    required this.db,
    required this.inner,
    required this.ownerId,
  });
  final HisaabDatabase db;
  final CanonicalTransport inner;
  final String ownerId;
  static const cacheKey = 'canonicalWireCacheV2';
  _Cache? _staged, _prepared;
  String? _originCursor;
  int? _originEpoch;
  Map<String, dynamic>? _preparedResponse;

  void _own(Map<String, dynamic> response) {
    if (response['ownerId'] != ownerId) {
      throw StateError('Account response could not be verified.');
    }
  }

  Future<_Cache?> _base(String cursor, int epoch) async {
    if (_originCursor == cursor &&
        _originEpoch == epoch &&
        _staged?.epoch == epoch) {
      return _staged;
    }
    try {
      final text = await db.preference(cacheKey);
      if (text == null ||
          text.isEmpty ||
          utf8.encode(text).length > _maxCacheBytes) {
        return null;
      }
      final stored = jsonDecode(text) as Map<String, dynamic>;
      final sum = stored.remove('checksum');
      if (sum != _checksum(stored) ||
          stored['owner'] != ownerId ||
          stored['epoch'] != epoch ||
          stored['cursor'] != cursor ||
          !_tag.hasMatch(stored['tag'] as String)) {
        return null;
      }
      return _Cache(
        ownerId,
        epoch,
        cursor,
        stored['tag'] as String,
        stored['state'] as Map<String, dynamic>,
        (stored['assets'] as Map).cast<String, String>(),
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Map<String, dynamic>> call(Map<String, dynamic> request) async {
    if (request['action'] != 'pull') return inner.call(request);
    _prepared = null;
    _preparedResponse = null;
    final meta = await db.select(db.vaultMetaTable).getSingle();
    if (meta.ownerId != ownerId) {
      throw StateError('Sync belongs to a different vault.');
    }
    final cursor = meta.lastCursor.toString(), epoch = meta.restoreEpoch;
    var base = await _base(cursor, epoch);
    var forceFull = request.containsKey('after') && request['after'] == null;
    for (var attempt = 0; attempt < 2; attempt++) {
      final response = await inner.call({
        'action': 'pull',
        'wireVersion': 2,
        'after': forceFull ? null : base?.cursor,
        'epoch': epoch,
        'tag': forceFull ? null : base?.tag,
      });
      _own(response);
      if (response['status'] == 'deleted') return response;
      if (response['status'] == 'history_review') {
        throw SyncHistoryReviewRequired();
      }
      if (response['status'] != 'active') {
        throw StateError(
          'Account history needs review. Your records are kept.',
        );
      }
      if (response['epoch'] != epoch) return {...response, 'state': null};
      final nextCursor = BigInt.parse(response['cursor'] as String);
      if (nextCursor < meta.lastCursor) {
        throw StateError(
          'Server history moved backwards. Your records are kept.',
        );
      }
      if (response['wireVersion'] != 2) {
        if (response.containsKey('wireVersion')) {
          throw StateError(
            'Update Hisaab before syncing this service version.',
          );
        }
        // Empty bootstrap/old service reconciliation remains a complete ledger.
        if (response['unchanged'] == true && !request.containsKey('after')) {
          final full = await inner.call({
            'action': 'pull',
            'after': null,
            'epoch': epoch,
          });
          _own(full);
          if (full['status'] == 'history_review') {
            throw SyncHistoryReviewRequired();
          }
          return full;
        }
        return response;
      }
      if (response['unchanged'] == true) {
        if (base == null ||
            base.cursor != response['cursor'] ||
            base.tag != response['tag']) {
          throw StateError('Sync base is unavailable.');
        }
        if (request.containsKey('after')) return {...response, 'state': null};
      }
      Map<String, dynamic> wire;
      if (response['unchanged'] == true) {
        wire = _copy(base!.state);
      } else if (response['mode'] == 'full') {
        wire = _copy(response['state'] as Map<String, dynamic>);
      } else if (response['mode'] == 'delta') {
        if (base == null ||
            response['base'] != base.cursor ||
            response['baseTag'] != base.tag) {
          throw StateError('Sync base changed.');
        }
        wire = _copy(base.state);
        var at = base.cursor, tag = base.tag;
        final patches = response['patches'] as List;
        if (patches.isEmpty || patches.length > 128) {
          throw StateError('Invalid sync patch count.');
        }
        for (final raw in patches) {
          final patch = raw as Map<String, dynamic>;
          if (patch['from'] != at ||
              patch['fromTag'] != tag ||
              BigInt.parse(patch['to'] as String) <= BigInt.parse(at)) {
            throw StateError('Sync patch history is incomplete.');
          }
          wire = _patch(wire, patch);
          at = patch['to'] as String;
          tag = patch['tag'] as String;
        }
        if (at != response['cursor'] || tag != response['tag']) {
          throw StateError('Sync patch head changed.');
        }
      } else {
        throw StateError('Unsupported sync response.');
      }
      final tag = response['tag'] as String;
      if (!_tag.hasMatch(tag)) throw StateError('Invalid sync version.');
      try {
        final candidate = await _hydrate(
          wire,
          base?.assets ?? {},
          nextCursor.toString(),
          epoch,
          tag,
        );
        final state = _inline(candidate.state, candidate.assets);
        // Structural validation is done before publishing either cache or money.
        PortableBackup.validateLedger(LedgerCodec.decode(state));
        final result = {...response, 'state': state};
        _staged = candidate;
        _originCursor = cursor;
        _originEpoch = epoch;
        _prepared = candidate;
        _preparedResponse = result;
        return result;
      } on _MissingAssets {
        base =
            null; // A photo changed during lookup. Reconcile a fresh full head.
        forceFull = true;
      } on _Deleted catch (deleted) {
        return deleted.response;
      }
    }
    throw StateError(
      'Photos changed during sync. Your device records are kept; retry.',
    );
  }

  Map<String, dynamic> _patch(
    Map<String, dynamic> previous,
    Map<String, dynamic> patch,
  ) {
    final next = Map<String, dynamic>.from(patch['meta'] as Map);
    final sets = patch['sets'] as Map,
        drops = patch['drops'] as Map,
        orders = patch['orders'] as Map;
    if ([
      sets,
      drops,
      orders,
    ].any((part) => part.keys.any((key) => !_collections.contains(key)))) {
      throw StateError('Unsupported sync collection.');
    }
    if (next.keys.any(_collections.contains)) {
      throw StateError('Invalid sync metadata.');
    }
    for (final kind in _collections) {
      final rows = <String, Map<String, dynamic>>{};
      for (final value in previous[kind] as List) {
        final row = value as Map<String, dynamic>;
        if (rows.containsKey(row['id'])) {
          throw StateError('Duplicate sync record.');
        }
        rows[row['id'] as String] = row;
      }
      final removed = <String>{};
      for (final id in (drops[kind] as List?) ?? []) {
        if (id is! String || !removed.add(id) || rows.remove(id) == null) {
          throw StateError('Invalid removed sync record.');
        }
      }
      final changed = <String>{};
      for (final value in (sets[kind] as List?) ?? []) {
        final row = value as Map<String, dynamic>;
        final id = row['id'] as String;
        if (!changed.add(id) || removed.contains(id)) {
          throw StateError('Duplicate changed sync record.');
        }
        rows[id] = row;
      }
      final order = (orders[kind] as List?)?.cast<String>();
      if (order != null &&
          (order.length != rows.length ||
              order.toSet().length != rows.length ||
              !order.every(rows.containsKey))) {
        throw StateError('Invalid sync order.');
      }
      next[kind] = [for (final id in order ?? rows.keys) rows[id]!];
    }
    return next;
  }

  Set<String> _versions(Map<String, dynamic> wire) {
    final refs = <String>{};
    void photo(Object? value) {
      if (value == null || value == '') return;
      if (value is! String || !_photo.hasMatch(value)) {
        throw StateError('Invalid private photo reference.');
      }
      refs.add(value);
    }

    photo((wire['profile'] as Map)['photo']);
    for (final person in wire['people'] as List) {
      photo((person as Map)['photo']);
    }
    if (refs.length > 2048) {
      throw StateError('This copy exceeds the supported photo count.');
    }
    return refs;
  }

  Future<_Cache> _hydrate(
    Map<String, dynamic> wire,
    Map<String, String> known,
    String cursor,
    int epoch,
    String tag,
  ) async {
    if (utf8.encode(jsonEncode(wire)).length > _maxCacheBytes) {
      throw StateError('Sync copy exceeds the supported size.');
    }
    final refs = _versions(wire);
    final assets = <String, String>{};
    for (final ref in refs) {
      final value = known[ref];
      if (value != null && _validAsset(ref, value)) assets[ref] = value;
    }
    final missing = refs.where((ref) => !assets.containsKey(ref)).toList();
    for (var start = 0; start < missing.length; start += 8) {
      final batch = missing.skip(start).take(8).toList();
      final response = await inner.call({
        'action': 'photos',
        'versions': batch,
      });
      _own(response);
      if (response['status'] == 'deleted') throw _Deleted(response);
      if (response['status'] == 'asset_missing') throw _MissingAssets();
      if (response['status'] != 'assets' || response['assets'] is! Map) {
        throw StateError('Private photos are unavailable.');
      }
      final found = response['assets'] as Map;
      if (found.length != batch.length) {
        throw StateError('Photo batch changed.');
      }
      for (final ref in batch) {
        final value = found[ref];
        if (value is! String || !_validAsset(ref, value)) {
          throw StateError('Private photo verification failed.');
        }
        assets[ref] = value;
      }
    }
    final cache = _Cache(ownerId, epoch, cursor, tag, wire, assets);
    if (utf8.encode(jsonEncode(cache.body)).length > _maxCacheBytes) {
      throw StateError('Sync copy exceeds the supported cache size.');
    }
    return cache;
  }

  bool _validAsset(String ref, String value) {
    if (value.length > 100000 ||
        'hisaab-photo-v1:${sha256.convert(utf8.encode(value))}' != ref) {
      return false;
    }
    try {
      LedgerState.validatePhoto(value);
      return true;
    } catch (_) {
      return false;
    }
  }

  Map<String, dynamic> _inline(
    Map<String, dynamic> wire,
    Map<String, String> assets,
  ) {
    final state = _copy(wire);
    void restore(Map row) {
      final value = row['photo'];
      if (value is String && value.startsWith('hisaab-photo-v1:')) {
        final asset = assets[value];
        if (asset == null) throw StateError('Private photo is unavailable.');
        row['photo'] = asset;
      }
    }

    restore(state['profile'] as Map);
    for (final person in state['people'] as List) {
      restore(person as Map);
    }
    return state;
  }

  @override
  Future<void> acceptProjection(Map<String, dynamic> response) async {
    final meta = await db.select(db.vaultMetaTable).getSingle();
    if (meta.ownerId != ownerId) {
      throw StateError('Sync belongs to a different vault.');
    }
    if (!identical(response, _preparedResponse)) {
      // A legacy bootstrap invalidates an obsolete v2 base, without changing keys.
      await db.setPreference(cacheKey, '');
      return;
    }
    final cache = _prepared!;
    if (cache.owner != ownerId ||
        cache.cursor != response['cursor'] ||
        cache.epoch != response['epoch']) {
      throw StateError('Sync cache ownership changed.');
    }
    final body = cache.body;
    await db.setPreference(
      cacheKey,
      jsonEncode({...body, 'checksum': _checksum(body)}),
    );
    _staged = null;
    _originCursor = null;
    _originEpoch = null;
  }
}
