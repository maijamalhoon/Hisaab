import 'dart:convert';
import 'dart:js_interop';

import 'package:hisaab/domain/ledger_engine.dart';
import 'package:hisaab/domain/ledger_codec.dart';
import 'package:hisaab/domain/ledger_commands.dart';

@JS('globalThis.hisaabApply')
external set _apply(JSFunction function);

void main() {
  _apply = ((JSString input) {
    try {
      final request = jsonDecode(input.toDart) as Map<String, dynamic>;
      final state = request['state'] == null
          ? LedgerState.withDefaults()
          : LedgerCodec.decode(request['state'] as Map<String, dynamic>);
      var result = request['kind'] == null
          ? state
          : LedgerCommands.apply(
              state,
              request['op'] as String,
              request['kind'] as String,
              request['payload'] as Map<String, dynamic>,
            ).state;
      if (request['commands'] != null) {
        final commands = (request['commands'] as List)
            .cast<Map<String, dynamic>>();
        if (request['state'] != null ||
            request['kind'] != null ||
            commands.isEmpty ||
            commands.length > 2048 ||
            commands.map((c) => c['op']).toSet().length != commands.length) {
          throw const FormatException();
        }
        for (final command in commands) {
          final next = LedgerCommands.apply(
            result,
            command['op'] as String,
            command['kind'] as String,
            command['payload'] as Map<String, dynamic>,
          ).state;
          LedgerCodec.validateChangedMoney(next, result);
          result = next;
        }
      }
      final wire = LedgerCodec.encode(result);
      // Round-trip checks ensure every projected amount stays in signed int64.
      LedgerCodec.decode(wire);
      return jsonEncode({'status': 'accepted', 'state': wire}).toJS;
    } on DomainValidationException catch (e) {
      return jsonEncode({
        'status': 'review',
        'reason': e.message,
        'code': e.code,
      }).toJS;
    } catch (_) {
      return jsonEncode({
        'status': 'review',
        'reason': 'This change has invalid or unsupported data. Update Hisaab or record it again.',
        'code': 'invalid_command',
      }).toJS;
    }
  }).toJS;
}
