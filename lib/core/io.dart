import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

export 'io_native.dart' if (dart.library.js_interop) 'io_web.dart';

const _maxFileBytes = 8 * 1024 * 1024;

Future<({String name, Uint8List bytes})?> upload(String accept) async {
  final extensions = accept
      .split(',')
      .map((part) => part.trim().toLowerCase())
      .where((part) => part.startsWith('.') && part.length > 1)
      .map((part) => part.substring(1))
      .toSet()
      .toList();
  final result = await FilePicker.platform.pickFiles(
    type: extensions.isEmpty ? FileType.any : FileType.custom,
    allowedExtensions: extensions.isEmpty ? null : extensions,
    withData: true,
  );
  if (result == null || result.files.isEmpty) return null;
  final file = result.files.single;
  final bytes = file.bytes;
  if (file.size > _maxFileBytes ||
      (bytes != null && bytes.lengthInBytes > _maxFileBytes)) {
    throw const FormatException('Choose a file of 8 MB or less.');
  }
  if (extensions.isNotEmpty &&
      !extensions.any((extension) => file.name.toLowerCase().endsWith('.$extension'))) {
    throw FormatException('Choose a ${extensions.map((e) => '.$e').join(' or ')} file.');
  }
  if (bytes == null || bytes.isEmpty) {
    throw const FormatException('The selected file is empty or could not be read.');
  }
  return (name: file.name, bytes: bytes);
}
