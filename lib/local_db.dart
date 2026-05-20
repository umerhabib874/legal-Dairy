import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class LocalDB {
  static final LocalDB instance = LocalDB._init();
  static Database? _database;

  LocalDB._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB();
    return _database!;
  }

  Future<Database> _initDB() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'daily_diary.db');

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
    );
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE users(
        localId INTEGER PRIMARY KEY AUTOINCREMENT,
        id TEXT,
        name TEXT,
        email TEXT UNIQUE,
        phone TEXT,
        designation TEXT,
        password TEXT,
        createdAt TEXT,
        syncStatus INTEGER
      )
    ''');
  }

  // ---------------- INSERT ----------------

  Future<void> insertUser(Map<String, dynamic> data) async {
    final db = await database;
    await db.insert(
      'users',
      data,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------- READ ----------------

  Future<List<Map<String, dynamic>>> getUsers() async {
    final db = await database;
    return await db.query('users', orderBy: 'createdAt DESC');
  }

  Future<List<Map<String, dynamic>>> getUnsyncedUsers() async {
    final db = await database;
    return await db.query('users', where: 'syncStatus = 0');
  }

  // ---------------- UPDATE ----------------

  Future<void> updateUser(Map<String, dynamic> data, String email) async {
    final db = await database;
    data['syncStatus'] = 0; // mark dirty again
    await db.update(
      'users',
      data,
      where: 'email = ?',
      whereArgs: [email],
    );
  }

  Future<void> markUserSynced(String email) async {
    final db = await database;
    await db.update(
      'users',
      {'syncStatus': 1},
      where: 'email = ?',
      whereArgs: [email],
    );
  }

  // ---------------- DELETE ----------------

  Future<void> deleteUser(String email) async {
    final db = await database;
    await db.delete('users', where: 'email = ?', whereArgs: [email]);
  }

  // ---------------- EXTRA ----------------

  Future<void> clearUsers() async {
    final db = await database;
    await db.delete('users');
  }
}
