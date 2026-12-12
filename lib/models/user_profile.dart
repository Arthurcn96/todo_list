import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

class UserProfile {
  const UserProfile({
    required this.name,
    this.photoBytes,
  });

  final String name;
  final Uint8List? photoBytes;

  static const _nameKey = 'user_profile_name';
  static const _photoKey = 'user_profile_photo_base64';

  static Future<UserProfile?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = prefs.getString(_nameKey);
      if (name == null || name.trim().isEmpty) return null;

      final photoBase64 = prefs.getString(_photoKey);
      Uint8List? photoBytes;
      if (photoBase64 != null && photoBase64.isNotEmpty) {
        try {
          photoBytes = base64Decode(photoBase64);
        } catch (_) {}
      }

      return UserProfile(name: name.trim(), photoBytes: photoBytes);
    } catch (_) {
      return null;
    }
  }

  static Future<void> save({
    required String name,
    Uint8List? photoBytes,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_nameKey, name.trim());
      if (photoBytes != null && photoBytes.isNotEmpty) {
        await prefs.setString(_photoKey, base64Encode(photoBytes));
      } else {
        await prefs.remove(_photoKey);
      }
    } catch (_) {}
  }
}
