import 'package:shared_preferences/shared_preferences.dart';

class AppMemory {
  // We use these constants to ensure saving and clearing use the EXACT same key
  static const String _pageKey = 'last_page';
  static const String _roleKey = 'user_role';

  // --- EXISTING LOGIC (Fixed Key) ---
  static Future<void> saveLastPage(String title) async {
    final prefs = await SharedPreferences.getInstance();
    // Use _pageKey consistently
    await prefs.setString(_pageKey, title);
    print("DEBUG: Saved '$title' to SharedPreferences");
  }

  static Future<String?> getLastPage() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_pageKey);
  }

  // --- NEW LOGIC (To handle different users) ---
  static Future<void> saveRole(String role) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_roleKey, role);
  }

  static Future<String?> getRole() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_roleKey);
  }

  // --- FIXED CLEAR LOGIC ---
  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    // This now wipes BOTH the page and the role
    await prefs.remove(_pageKey);
    await prefs.remove(_roleKey);
    print("DEBUG: Memory Cleared Successfully");
  }
}