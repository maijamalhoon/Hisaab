import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import 'portable_backup.dart';

abstract interface class BackupFiles {
  Future<String?> pickBackup();
  Future<bool> save(String name, String contents);
}

/// Native document pickers keep file access scoped to the user's selection.
/// Recovery keys and decrypted snapshots are never written to temporary files.
class DeviceBackupFiles implements BackupFiles {
  const DeviceBackupFiles();

  @override
  Future<String?> pickBackup() async {
    final file = await FilePicker.pickFile(
      dialogTitle: 'Choose a Hisaab backup',
      type: FileType.custom,
      allowedExtensions: ['hisaab'],
    );
    if (file == null) return null;
    final size = await file.length();
    const limit = BackupCipher.maxBytes * 2;
    if (size != null && size > limit) {
      throw const BackupProblem('This file exceeds the supported size.');
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in file.readAsByteStream()) {
      if (bytes.length + chunk.length > limit) {
        throw const BackupProblem('This file exceeds the supported size.');
      }
      bytes.add(chunk);
    }
    try {
      return utf8.decode(bytes.takeBytes());
    } on FormatException {
      throw const BackupProblem('This is not a supported Hisaab backup.');
    }
  }

  @override
  Future<bool> save(String name, String contents) async =>
      await FilePicker.saveFile(
        dialogTitle: 'Save your Hisaab file',
        fileName: name,
        bytes: Uint8List.fromList(utf8.encode(contents)),
      ) !=
      null;
}
