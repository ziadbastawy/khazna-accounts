import 'package:shared_preferences/shared_preferences.dart';

const _prefsKey = 'board_key';

Future<String?> loadBoardKey() async =>
    (await SharedPreferences.getInstance()).getString(_prefsKey);

Future<void> saveBoardKey(String key) async =>
    (await SharedPreferences.getInstance()).setString(_prefsKey, key);

Future<void> clearBoardKey() async =>
    (await SharedPreferences.getInstance()).remove(_prefsKey);

/// Accepts the whole secret link (`https://…/#key=abc`) or just the key.
String? parseBoardKey(String input) {
  final text = input.trim();
  if (text.isEmpty) return null;
  final match = RegExp(r'[#?&]key=([A-Za-z0-9_-]+)').firstMatch(text);
  if (match != null) return match.group(1);
  if (RegExp(r'^[A-Za-z0-9_-]{8,}$').hasMatch(text)) return text;
  return null;
}
