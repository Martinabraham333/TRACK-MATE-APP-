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
      version: 10,
      onCreate: (db, version) async {
        await db.execute(
            'CREATE TABLE CATEGORY (CATEG_ID INTEGER PRIMARY KEY, CATEG_NAME TEXT)');

        await db.execute(
            'CREATE TABLE EXPENSE (EXPENSE_ID INTEGER PRIMARY KEY, AMOUNT REAL, DATE TEXT, CATEG_ID INTEGER, NOTE TEXT, TITLE TEXT NOT NULL DEFAULT \'\', ACCOUNT_ID INTEGER, FOREIGN KEY(CATEG_ID) REFERENCES CATEGORY(CATEG_ID) ON DELETE CASCADE)');

        await db.execute(
            'CREATE TABLE BUDGET ('
            'BUDGET_ID INTEGER PRIMARY KEY, '
            'CATEG_ID INTEGER, '
            'BUDGET_AMOUNT REAL, '
            'DATE TEXT, '
            'FOREIGN KEY(CATEG_ID) REFERENCES CATEGORY(CATEG_ID) ON DELETE CASCADE)');

        await _createWorkoutAndDiaryTables(db);
        await _createMoneyAccountsAndMigrate(db);
        await _createRecycleBinTable(db);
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
        if (oldVersion < 6) {
          await _createWorkoutTrackerTables(db);
        }
        if (oldVersion < 7) {
          await _upgradeWorkoutDetailsToV7(db);
        }
        if (oldVersion < 8) {
          await _createIncomeTable(db);
        }
        if (oldVersion < 9) {
          await _createMoneyAccountsAndMigrate(db);
        }
        if (oldVersion < 10) {
          await _createRecycleBinTable(db);
        }
      },
      onOpen: (db) async {
    
        await db.execute('PRAGMA FOREIGN_KEYS=ON');
        await _seedDefaultExercisesIfEmpty(db);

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
  await _createWorkoutTrackerTables(db);
  await _createIncomeTable(db);
}

Future<void> _createIncomeTable(Database db) async {
  await db.execute('''
    CREATE TABLE IF NOT EXISTS INCOME (
      INCOME_ID INTEGER PRIMARY KEY AUTOINCREMENT,
      TITLE TEXT NOT NULL,
      AMOUNT REAL NOT NULL,
      DATE TEXT NOT NULL,
      CATEGORY TEXT NOT NULL DEFAULT 'Other',
      DESCRIPTION TEXT NOT NULL DEFAULT '',
      ACCOUNT_ID INTEGER,
      CREATED_AT TEXT NOT NULL
    )
  ''');
}

Future<void> _createMoneyAccountsAndMigrate(Database db) async {
  await db.execute('''
    CREATE TABLE IF NOT EXISTS ACCOUNTS (
      ACCOUNT_ID INTEGER PRIMARY KEY AUTOINCREMENT,
      NAME TEXT NOT NULL,
      TYPE TEXT NOT NULL,
      OPENING_BALANCE REAL NOT NULL DEFAULT 0,
      CREATED_AT TEXT NOT NULL,
      UPDATED_AT TEXT NOT NULL
    )
  ''');

  final incomeCols = await db.rawQuery('PRAGMA table_info(INCOME)');
  final incomeColNames =
      incomeCols.map((c) => (c['name'] ?? '').toString().toUpperCase()).toSet();
  if (!incomeColNames.contains('ACCOUNT_ID')) {
    await db.execute('ALTER TABLE INCOME ADD COLUMN ACCOUNT_ID INTEGER');
  }

  final expenseCols = await db.rawQuery('PRAGMA table_info(EXPENSE)');
  final expenseColNames =
      expenseCols.map((c) => (c['name'] ?? '').toString().toUpperCase()).toSet();
  if (!expenseColNames.contains('ACCOUNT_ID')) {
    await db.execute('ALTER TABLE EXPENSE ADD COLUMN ACCOUNT_ID INTEGER');
  }
  if (!expenseColNames.contains('TITLE')) {
    await db.execute(
      "ALTER TABLE EXPENSE ADD COLUMN TITLE TEXT NOT NULL DEFAULT ''",
    );
  }
}

Future<void> _createWorkoutTrackerTables(Database db) async {
  await db.execute('''
    CREATE TABLE IF NOT EXISTS exercises (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL,
      category TEXT NOT NULL,
      is_custom INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL
    )
  ''');

  await db.execute('''
    CREATE TABLE IF NOT EXISTS workouts (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      workout_date TEXT NOT NULL UNIQUE,
      notes TEXT NOT NULL DEFAULT '',
      status TEXT NOT NULL DEFAULT 'unfinished',
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
  ''');

  await db.execute('''
    CREATE TABLE IF NOT EXISTS workout_details (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      workout_id INTEGER NOT NULL,
      exercise_id INTEGER NOT NULL,
      sets INTEGER NOT NULL DEFAULT 3,
      reps INTEGER NOT NULL DEFAULT 10,
      weight REAL NOT NULL DEFAULT 0,
      measurement_type TEXT NOT NULL DEFAULT 'reps',
      target_value REAL NOT NULL DEFAULT 10,
      completed_value REAL NOT NULL DEFAULT 0,
      is_completed INTEGER NOT NULL DEFAULT 0,
      is_skipped INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL,
      FOREIGN KEY(workout_id) REFERENCES workouts(id) ON DELETE CASCADE,
      FOREIGN KEY(exercise_id) REFERENCES exercises(id) ON DELETE RESTRICT
    )
  ''');
}

Future<void> _upgradeWorkoutDetailsToV7(Database db) async {
  final cols = await db.rawQuery('PRAGMA table_info(workout_details)');
  final names = cols.map((c) => (c['name'] ?? '').toString()).toSet();
  if (!names.contains('measurement_type')) {
    await db.execute(
      "ALTER TABLE workout_details ADD COLUMN measurement_type TEXT NOT NULL DEFAULT 'sets_reps'",
    );
  }
  if (!names.contains('target_value')) {
    await db.execute(
      'ALTER TABLE workout_details ADD COLUMN target_value REAL NOT NULL DEFAULT 3',
    );
  }
  if (!names.contains('completed_value')) {
    await db.execute(
      'ALTER TABLE workout_details ADD COLUMN completed_value REAL NOT NULL DEFAULT 0',
    );
  }
  await _seedDefaultExercisesIfEmpty(db);
}

Future<void> _seedDefaultExercisesIfEmpty(Database db) async {
  try {
    final existing = await db.query('exercises', columns: ['name']);
    final existingNames = existing
        .map((r) => (r['name'] ?? '').toString().trim().toLowerCase())
        .toSet();

    final nowIso = DateTime.now().toIso8601String();
    const defaults = <(String, String)>[
      ('Jumping Jacks', 'Cardio'),
      ('Running', 'Cardio'),
      ('Walking', 'Cardio'),
      ('Weight Lifting', 'Chest'),
      ('Push-ups', 'Chest'),
      ('Squats', 'Legs'),
      ('Plank', 'Abs'),
      ('Cycling', 'Cardio'),
      ('Skipping', 'Cardio'),
      ('Sit-ups', 'Abs'),
      ('Yoga', 'Other'),
    ];

    final batch = db.batch();
    bool hasInserts = false;
    for (final item in defaults) {
      if (!existingNames.contains(item.$1.toLowerCase())) {
        batch.insert('exercises', {
          'name': item.$1,
          'category': item.$2,
          'is_custom': 0,
          'created_at': nowIso,
        });
        hasInserts = true;
      }
    }
    if (hasInserts) {
      await batch.commit(noResult: true);
    }
  } catch (_) {}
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

Future<void> _createRecycleBinTable(Database db) async {
  await db.execute('''
    CREATE TABLE IF NOT EXISTS RECYCLE_BIN (
      BIN_ID INTEGER PRIMARY KEY AUTOINCREMENT,
      ITEM_TYPE TEXT NOT NULL,
      ORIGINAL_ID INTEGER NOT NULL,
      TITLE TEXT NOT NULL,
      SUBTITLE TEXT NOT NULL DEFAULT '',
      PAYLOAD_JSON TEXT NOT NULL,
      DELETED_AT TEXT NOT NULL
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

