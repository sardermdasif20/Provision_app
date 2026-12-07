import 'package:flutter/services.dart';

/// Copies an export on native platforms. A false result means it was copied.
Future<bool> download(String name, String text, String type) async {
  final data = ClipboardData(text: text);
  await Clipboard.setData(data);
  return false;
}
