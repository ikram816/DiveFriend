import 'package:shared_preferences/shared_preferences.dart';

/// Menyimpan ID spot favorit secara lokal, terpisah untuk setiap pengguna.
class FavoriteStore {
  String _key(int userId) => 'user_favorites_$userId';

  Future<Set<String>> load(int userId) async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_key(userId)) ?? const <String>[]).toSet();
  }

  Future<void> save(int userId, Set<String> spotIds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key(userId), spotIds.toList());
  }

  /// Menghapus favorit milik [userId] (dipakai saat akun dihapus).
  Future<void> clear(int userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(userId));
  }
}
