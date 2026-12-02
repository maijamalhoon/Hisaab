import 'dart:convert';

import 'package:hisaab/domain/ledger_codec.dart';
import 'package:hisaab/domain/ledger_commands.dart';
import 'package:hisaab/domain/ledger_engine.dart';
import 'package:hisaab/sync/canonical_sync.dart';

class FakeCanonicalServer implements CanonicalTransport {
  LedgerState state = LedgerState.withDefaults();
  final receipts = <String, ({String payload, Map<String, dynamic> result})>{};
  int cursor = 0, epoch = 1;
  bool losePull = false, failAfterReview = false;
  bool loseResponse = false;
  @override
  Future<Map<String, dynamic>> call(Map<String, dynamic> request) async {
    if (request['action'] == 'pull') {
      if (losePull) {
        losePull = false;
        throw StateError('Pull failed');
      }
      return {
        'status': 'active',
        'state': LedgerCodec.encode(state),
        'cursor': '$cursor',
        'epoch': epoch,
      };
    }
    final op = request['op'] as String,
        encoded = jsonEncode({
          'kind': request['kind'],
          'payload': request['payload'],
        });
    final previous = receipts[op];
    if (previous != null) {
      if (previous.payload != encoded) {
        throw StateError('Operation identity reused');
      }
      return previous.result;
    }
    Map<String, dynamic> response;
    try {
      state = LedgerCommands.apply(
        state,
        op,
        request['kind'] as String,
        request['payload'] as Map<String, dynamic>,
      ).state;
      cursor++;
      response = {'status': 'accepted'};
    } on DomainValidationException catch (e) {
      response = {'status': 'review', 'reason': e.message};
      if (failAfterReview) {
        failAfterReview = false;
        losePull = true;
      }
    }
    receipts[op] = (payload: encoded, result: response);
    if (loseResponse) {
      loseResponse = false;
      throw StateError('Response lost after commit');
    }
    return response;
  }
}
