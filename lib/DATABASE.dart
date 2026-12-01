import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

late Database db;

Future<bool> checkDatabaseExists() async {
  try {
    final dbPath = p.join(await getDatabasesPath(), 'trackmate.db');
    return await databaseExists(dbPath);
  } catch (_) {
    return false;
  }
}

initDatabase() async {
  try {
    db = await openDatabase(
      'trackmate.db',
      version: 5,
      onCreate: (db, version) async {
        await db.execute(
            'CREATE TABLE CATEGORY (CATEG_ID INTEGER PRIMARY KEY, CATEG_NAME TEXT)');

        await db.execute(
            'CREATE TABLE EXPENSE (EXPENSE_ID INTEGER PRIMARY KEY, AMOUNT REAL, DATE TEXT, CATEG_ID INTEGER, NOTE TEXT, FOREIGN KEY(CATEG_ID) REFERENCES CATEGORY(CATEG_ID) ON DELETE CASCADE)');

        await db.execute(
            'CREATE TABLE BUDGET ('
            'BUDGET_ID INTEGER PRIMARY KEY, '
            'CATEG_ID INTEGER, '
            'BUDGET_AMOUNT REAL, '
            'DATE TEXT, '
            'FOREIGN KEY(CATEG_ID) REFERENCES CATEGORY(CATEG_ID) ON DELETE CASCADE)');

        await _createWorkoutAndDiaryTables(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE EXPENSE ADD COLUMN NOTE TEXT');
        }
        if (oldVersion < 3) {
          await _createWorkoutAndDiaryTables(db);
        }
        if (oldVersion < 4) {
          await _createNotesTable(db);
        }
        if (oldVersion < 5) {
          await _createRemindersTable(db);
        }
      },
      onOpen: (db) async {
    
        await db.execute('PRAGMA FOREIGN_KEYS=ON');

 List<Map<String, dynamic>> existingCategories = await db.query('CATEGORY');

     if (existingCategories.isEmpty) {  // Insert only if table is empty
          Batch batch = db.batch();
          List<String> categories = [
            'Food',
            'Transportation',
            'Entertainment',
            'Shopping',
            'Healthcare',
            'Education',
            'Bills & Utilities',
            'Rent',
            'Investments',
        
            'Travel',
            'Personal Care',
            'Subscriptions',
            'Others',
            'Savings',
            'No Expense Added'
          ];

          for (String category in categories) {
            batch.rawInsert('INSERT INTO CATEGORY (CATEG_NAME) VALUES (?)', [category]);
          }
          await batch.commit();
          print("Categories inserted as this is the first app launch.");
        } else {
          print("Categories already present.");
        }
      },
    );
    print("DATABASE INITIALIZED...");
  } catch (e) {
    print("DATABASE ERROR: $e");
  }
}





Future<void> _createWorkoutAndDiaryTables(Database db) async {
  await db.execute('''
    CREATE TABLE IF NOT EXISTS WORKOUT (
      WORKOUT_ID INTEGER PRIMARY KEY AUTOINCREMENT,
      NAME TEXT NOT NULL,
      DESCRIPTION TEXT,
      TYPE TEXT NOT NULL,
      TARGET_DURATION INTEGER,
      CREATED_AT TEXT NOT NULL
    )
  ''');

  await db.execute('''
    CREATE TABLE IF NOT EXISTS WORKOUT_LOG (
      LOG_ID INTEGER PRIMARY KEY AUTOINCREMENT,
      WORKOUT_ID INTEGER NOT NULL,
      DATE TEXT NOT NULL,
      COMPLETED_AT TEXT NOT NULL,
      DURATION_MINUTES INTEGER,
      SESSIONS_COUNT INTEGER NOT NULL DEFAULT 1,
      NOTES TEXT,
      FOREIGN KEY(WORKOUT_ID) REFERENCES WORKOUT(WORKOUT_ID) ON DELETE CASCADE
    )
  ''');

  await db.execute('''
    CREATE TABLE IF NOT EXISTS DIARY_ENTRY (
      ENTRY_ID INTEGER PRIMARY KEY AUTOINCREMENT,
      DATE TEXT NOT NULL UNIQUE,
      CIPHERTEXT TEXT NOT NULL,
      NONCE TEXT NOT NULL,
      MAC TEXT NOT NULL,
      UPDATED_AT TEXT NOT NULL
    )
  ''');

  await _createNotesTable(db);
  await _createRemindersTable(db);
}

Future<void> _createNotesTable(Database db) async {
  await db.execute('''
    CREATE TABLE IF NOT EXISTS QUICK_NOTE (
      NOTE_ID INTEGER PRIMARY KEY AUTOINCREMENT,
      TITLE TEXT NOT NULL,
      CONTENT TEXT NOT NULL,
      CREATED_AT TEXT NOT NULL,
      UPDATED_AT TEXT NOT NULL
    )
  ''');
}

Future<void> _createRemindersTable(Database db) async {
  await db.execute('''
    CREATE TABLE IF NOT EXISTS REMINDER (
      REMINDER_ID INTEGER PRIMARY KEY AUTOINCREMENT,
      TITLE TEXT NOT NULL,
      DESCRIPTION TEXT NOT NULL DEFAULT '',
      SCHEDULED_AT TEXT NOT NULL,
      IS_COMPLETED INTEGER NOT NULL DEFAULT 0,
      SOUND_NAME TEXT NOT NULL DEFAULT 'reminder_bell',
      CREATED_AT TEXT NOT NULL,
      UPDATED_AT TEXT NOT NULL
    )
  ''');
}

Future<void> resetDatabase() async {
  try {
    // Delete the existing database
    await deleteDatabase('trackmate.db');
    print("Old database removed.");
  } catch (e) {
    print("Error deleting database: $e");
  }
}

