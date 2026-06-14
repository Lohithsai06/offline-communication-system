import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/message_model.dart';

class ChatDatabase {
  static final ChatDatabase _instance = ChatDatabase._internal();
  factory ChatDatabase() => _instance;
  ChatDatabase._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'chat_database.db');
    return await openDatabase(path, version: 1, onCreate: _onCreate);
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE messages (
        id TEXT PRIMARY KEY,
        from_user TEXT NOT NULL,
        to_user TEXT NOT NULL,
        content TEXT NOT NULL,
        type TEXT NOT NULL,
        fileId TEXT,
        timestamp INTEGER NOT NULL
      )
    ''');
  }

  Future<void> saveMessage(MessageModel message) async {
    final db = await database;
    await db.insert('messages', {
      'id': message.id,
      'from_user': message.from,
      'to_user': message.to,
      'content': message.content,
      'type': message.type,
      'fileId': message.fileId,
      'timestamp': message.timestamp.millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<MessageModel>> getChatMessages(String user1, String user2) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'messages',
      where:
          '(from_user = ? AND to_user = ?) OR (from_user = ? AND to_user = ?)',
      whereArgs: [user1, user2, user2, user1],
      orderBy: 'timestamp ASC',
    );

    return List.generate(maps.length, (i) {
      return MessageModel(
        id: maps[i]['id'],
        from: maps[i]['from_user'],
        to: maps[i]['to_user'],
        content: maps[i]['content'],
        type: maps[i]['type'],
        fileId: maps[i]['fileId'],
        timestamp: DateTime.fromMillisecondsSinceEpoch(maps[i]['timestamp']),
      );
    });
  }

  Future<void> deleteMessage(String id) async {
    final db = await database;
    await db.delete('messages', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clearAllMessages() async {
    final db = await database;
    await db.delete('messages');
  }
}
