import 'dart:async';
import 'dart:convert';

import 'secure_key_store.dart';

/// Physical file/key identity. Recovery keeps the logical financial vault ID
/// while selecting a new file, database key and app-lock policy.
class VaultSlot {
  VaultSlot._(this.owner, this.id, this.keyName);
  final String owner, id, keyName;

  static bool validOwner(String owner) =>
      owner == 'local-device-profile' ||
      RegExp(r'^[a-fA-F0-9]{8}(?:-[a-fA-F0-9]{4}){3}-[a-fA-F0-9]{12}$')
          .hasMatch(owner);

  factory VaultSlot.original(String owner) {
    if (!validOwner(owner)) throw ArgumentError('Invalid vault owner.');
    return owner == 'local-device-profile'
        ? VaultSlot._(owner, 'alpha-local-v1', 'hisaab.alpha.v1.database-key')
        : VaultSlot._(
            owner,
            'user-$owner-v1',
            'hisaab.user.$owner.v1.database-key',
          );
  }

  factory VaultSlot.recovery(String owner, String nonce) {
    if (!validOwner(owner) || !RegExp(r'^[a-f0-9]{32}$').hasMatch(nonce)) {
      throw ArgumentError('Invalid recovery vault.');
    }
    return owner == 'local-device-profile'
        ? VaultSlot._(
            owner,
            'alpha-local-recovery-$nonce-v1',
            'hisaab.alpha.recovery.$nonce.v1.database-key',
          )
        : VaultSlot._(
            owner,
            'user-$owner-recovery-$nonce-v1',
            'hisaab.user.$owner.recovery.$nonce.v1.database-key',
          );
  }

  factory VaultSlot.parse(String owner, String id) {
    final original = VaultSlot.original(owner);
    if (id == original.id) return original;
    final prefix = owner == 'local-device-profile'
        ? 'alpha-local-recovery-'
        : 'user-$owner-recovery-';
    if (!id.startsWith(prefix) || !id.endsWith('-v1')) {
      throw StateError(
        'Protected vault selection is invalid. Records are kept.',
      );
    }
    final nonce = id.substring(prefix.length, id.length - 3);
    try {
      return VaultSlot.recovery(owner, nonce);
    } on ArgumentError {
      throw StateError(
        'Protected vault selection is invalid. Records are kept.',
      );
    }
  }
}

class VaultSelection {
  VaultSelection(this.active, this.sealed, this.staged);
  final VaultSlot active;
  final List<VaultSlot> sealed, staged;
  List<VaultSlot> get all => [active, ...sealed, ...staged];
}

/// One protected, read-back-verified pointer publishes only a ready recovery
/// vault. Staged/old files stay discoverable for retries and owner deletion.
/// No file or key is removed by registration, publication, cancellation or error.
class VaultRegistry {
  VaultRegistry({SecureKeyStore? store})
    : _store = store ?? const FlutterSecureKeyStore();
  final SecureKeyStore _store;
  static const _namespace = 'hisaab_vault_selection_v1';
  static final _locks = <String, Future<void>>{};

  Future<T> _exclusive<T>(String owner, Future<T> Function() action) async {
    VaultSlot.original(owner);
    final previous = _locks[owner];
    final done = Completer<void>();
    _locks[owner] = done.future;
    await previous;
    try {
      return await action();
    } finally {
      done.complete();
      if (identical(_locks[owner], done.future)) {
        unawaited(_locks.remove(owner));
      }
    }
  }

  Future<VaultSelection> read(String owner) =>
      _exclusive(owner, () => _read(owner));

  Future<VaultSelection> _read(String owner) async {
    final original = VaultSlot.original(owner);
    final raw = await _store.read(_namespace, owner);
    if (raw == null) return VaultSelection(original, [], []);
    try {
      final value = jsonDecode(raw) as Map<String, dynamic>;
      if (value['version'] != 1 || value['owner'] != owner) {
        throw const FormatException();
      }
      final active = VaultSlot.parse(owner, value['active'] as String);
      List<VaultSlot> slots(String name) => (value[name] as List)
          .cast<String>()
          .map((id) => VaultSlot.parse(owner, id))
          .toList();
      final selection = VaultSelection(
        active,
        slots('sealed'),
        slots('staged'),
      );
      if (selection.all.map((s) => s.id).toSet().length !=
          selection.all.length) {
        throw const FormatException();
      }
      return selection;
    } catch (_) {
      throw StateError(
        'Protected vault selection is unavailable. Records are kept.',
      );
    }
  }

  Future<void> _write(String owner, VaultSelection selection) async {
    final raw = jsonEncode({
      'version': 1,
      'owner': owner,
      'active': selection.active.id,
      'sealed': selection.sealed.map((s) => s.id).toList(),
      'staged': selection.staged.map((s) => s.id).toList(),
    });
    await _store.write(_namespace, owner, raw);
    if (await _store.read(_namespace, owner) != raw) {
      throw StateError(
        'Protected vault selection could not be verified. Records are kept.',
      );
    }
  }

  Future<void> register({
    required VaultSlot original,
    required VaultSlot candidate,
  }) => _exclusive(original.owner, () async {
    if (candidate.owner != original.owner ||
        candidate.id == VaultSlot.original(original.owner).id) {
      throw StateError(
        'Recovery must use a separate vault for the same owner.',
      );
    }
    final current = await _read(original.owner);
    if (current.active.id != original.id ||
        current.all.any((s) => s.id == candidate.id)) {
      throw StateError('Vault selection changed. Start recovery again.');
    }
    await _write(
      original.owner,
      VaultSelection(current.active, current.sealed, [
        ...current.staged,
        candidate,
      ]),
    );
  });

  Future<void> publish({
    required VaultSlot original,
    required VaultSlot candidate,
  }) => _exclusive(original.owner, () async {
    if (candidate.owner != original.owner) {
      throw StateError('Recovery belongs to another owner.');
    }
    final current = await _read(original.owner);
    if (current.active.id != original.id ||
        !current.staged.any((s) => s.id == candidate.id)) {
      throw StateError('Vault selection changed. Records are kept.');
    }
    await _write(
      original.owner,
      VaultSelection(candidate, [
        ...current.sealed,
        original,
      ], current.staged.where((s) => s.id != candidate.id).toList()),
    );
  });
}
