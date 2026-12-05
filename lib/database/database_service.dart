
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../app/services/backup_service.dart';
import '../app/services/logger_service.dart';
import '../app/services/vault_paths.dart';

class DatabaseService {
  Database? _database;
  String? _databasePath;

  /// Bump this and add a branch to [_onUpgrade] for every schema change.
  ///
  /// v1 - initial schema.
  /// v2 - fixed_deposits.fd_number and recurring_deposits.rd_number made
  ///      nullable, matching the models and the "optional" form fields.
  static const int databaseVersion = 2;

  /// Path of the open database, or null before it has been opened.
  String? get databasePath => _databasePath;

  /// Whether the database is currently open.
  bool get isOpen => _database != null;

  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }

    final dbPath = await VaultPaths.databaseFile();
    final backupDirectory = await VaultPaths.backupDirectory();

    _databasePath = dbPath;

    // Taken while the database is still closed, so the copy is consistent.
    await BackupService(
      databasePath: dbPath,
      backupDirectoryPath: backupDirectory.path,
    ).runLaunchBackup();

    LoggerService.info('Opening database: $dbPath');

    try {
      _database = await databaseFactory.openDatabase(
        dbPath,
        options: openOptions(),
      );

      LoggerService.info('Database connected successfully');

      return _database!;
    } catch (e, stackTrace) {
      LoggerService.error('Database connection failed', e, stackTrace);
      rethrow;
    }
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;

    LoggerService.info('Database connection closed');
  }

  // ---------------------------------------------------------
  // LIFECYCLE
  // ---------------------------------------------------------

  /// How Vault opens its database: version, pragmas, create and upgrade.
  static OpenDatabaseOptions openOptions() {
    return OpenDatabaseOptions(
      version: databaseVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onOpen: _onOpen,
    );
  }

  /// Foreign keys are left off until the schema is in place.
  ///
  /// `DROP TABLE` performs an implicit delete of every row, which fires
  /// `ON DELETE CASCADE` on child tables. A migration that rebuilds a parent
  /// table would therefore wipe its holders. `defer_foreign_keys` is not
  /// enough: it defers constraint *checks*, not cascade *actions*, and
  /// `foreign_keys` cannot be changed inside the transaction that wraps
  /// onCreate and onUpgrade. [_onOpen] turns enforcement on before the app
  /// gets the connection.
  static Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = OFF');
  }

  static Future<void> _onOpen(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  static Future<void> _onCreate(Database db, int version) async {
    LoggerService.info('Creating Vault database schema (v$version)');

    await _createTables(db);
    await _createIndexes(db);

    LoggerService.info('Vault database schema created');
  }

  static Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    LoggerService.info(
      'Upgrading Vault database from v$oldVersion to v$newVersion',
    );

    if (oldVersion < 2) {
      await _upgradeToV2(db);
    }

    LoggerService.info('Vault database upgraded to v$newVersion');
  }

  /// Makes the deposit reference numbers nullable.
  ///
  /// SQLite cannot drop a NOT NULL constraint in place, so each table is
  /// rebuilt. Foreign key enforcement is off for the whole upgrade - see
  /// [_onConfigure] for why that matters here.
  static Future<void> _upgradeToV2(Database db) async {
    // Stops the rename from tripping over child tables that briefly
    // reference a table which has just been dropped.
    await db.execute('PRAGMA legacy_alter_table = ON');

    try {
      await _rebuild(
        db,
        table: 'fixed_deposits',
        createTable: _fixedDepositsSchema,
        columns: _fixedDepositColumns,
        nullableColumn: 'fd_number',
        indexes: _fixedDepositIndexes,
      );

      await _rebuild(
        db,
        table: 'recurring_deposits',
        createTable: _recurringDepositsSchema,
        columns: _recurringDepositColumns,
        nullableColumn: 'rd_number',
        indexes: _recurringDepositIndexes,
      );
    } finally {
      await db.execute('PRAGMA legacy_alter_table = OFF');
    }
  }

  /// Copies [table] into a freshly created table carrying the current schema,
  /// turning blank values in [nullableColumn] into real nulls.
  static Future<void> _rebuild(
    Database db, {
    required String table,
    required String Function(String tableName) createTable,
    required List<String> columns,
    required String nullableColumn,
    required List<String> indexes,
  }) async {
    final temporaryName = '${table}_migrating';
    final columnList = columns.join(', ');

    final selected = columns
        .map(
          (column) => column == nullableColumn
              ? "NULLIF(TRIM($column), '') AS $column"
              : column,
        )
        .join(', ');

    await db.execute(createTable(temporaryName));

    await db.execute(
      'INSERT INTO $temporaryName ($columnList) '
      'SELECT $selected FROM $table',
    );

    await db.execute('DROP TABLE $table');
    await db.execute('ALTER TABLE $temporaryName RENAME TO $table');

    for (final index in indexes) {
      await db.execute(index);
    }

    LoggerService.info('Rebuilt table $table');
  }

  // ---------------------------------------------------------
  // SCHEMA
  // ---------------------------------------------------------

  static Future<void> _createTables(Database db) async {
    // 1. FAMILY MEMBERS
    await db.execute('''
      CREATE TABLE app_users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    // 2. BANKS AND BRANCHES
    // Each branch is stored as a separate bank record.
    await db.execute('''
      CREATE TABLE banks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bank_name TEXT NOT NULL,
        short_name TEXT NOT NULL,
        branch_name TEXT NOT NULL,
        ifsc_code TEXT NOT NULL COLLATE NOCASE UNIQUE,
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    // 3. SAVINGS ACCOUNTS
    await db.execute('''
      CREATE TABLE savings_accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_name TEXT NOT NULL,
        bank_id INTEGER NOT NULL,
        account_number TEXT NOT NULL,
        account_type TEXT NOT NULL,
        opened_on TEXT,
        closed_on TEXT,
        status TEXT NOT NULL DEFAULT 'Active'
          CHECK (status IN ('Active', 'Closed')),
        interest_rate REAL,
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,

        FOREIGN KEY (bank_id)
          REFERENCES banks(id)
          ON DELETE RESTRICT,

        CHECK (
          (status = 'Active' AND closed_on IS NULL)
          OR
          (status = 'Closed' AND closed_on IS NOT NULL)
        )
      )
    ''');

    // 4. SAVINGS ACCOUNT HOLDERS
    // Supports joint ownership.
    await db.execute('''
      CREATE TABLE savings_account_holders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        savings_account_id INTEGER NOT NULL,
        user_id INTEGER NOT NULL,

        FOREIGN KEY (savings_account_id)
          REFERENCES savings_accounts(id)
          ON DELETE CASCADE,

        FOREIGN KEY (user_id)
          REFERENCES app_users(id)
          ON DELETE RESTRICT,

        UNIQUE (savings_account_id, user_id)
      )
    ''');

    // 5. MONTHLY SAVINGS ACCOUNT BALANCE HISTORY
    // One snapshot per account per month. Balance is stored in paise.
    await db.execute('''
      CREATE TABLE account_balance_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        savings_account_id INTEGER NOT NULL,
        balance INTEGER NOT NULL,
        month TEXT NOT NULL,
        recorded_date TEXT NOT NULL,
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,

        FOREIGN KEY (savings_account_id)
          REFERENCES savings_accounts(id)
          ON DELETE RESTRICT,

        UNIQUE (savings_account_id, month)
      )
    ''');

    // 6. FIXED DEPOSITS
    await db.execute(_fixedDepositsSchema('fixed_deposits'));

    // 7. FIXED DEPOSIT HOLDERS
    await db.execute('''
      CREATE TABLE fd_holders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        fd_id INTEGER NOT NULL,
        user_id INTEGER NOT NULL,

        FOREIGN KEY (fd_id)
          REFERENCES fixed_deposits(id)
          ON DELETE CASCADE,

        FOREIGN KEY (user_id)
          REFERENCES app_users(id)
          ON DELETE RESTRICT,

        UNIQUE (fd_id, user_id)
      )
    ''');

    // 8. RECURRING DEPOSITS
    await db.execute(_recurringDepositsSchema('recurring_deposits'));

    // 9. RECURRING DEPOSIT HOLDERS
    await db.execute('''
      CREATE TABLE rd_holders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        rd_id INTEGER NOT NULL,
        user_id INTEGER NOT NULL,

        FOREIGN KEY (rd_id)
          REFERENCES recurring_deposits(id)
          ON DELETE CASCADE,

        FOREIGN KEY (user_id)
          REFERENCES app_users(id)
          ON DELETE RESTRICT,

        UNIQUE (rd_id, user_id)
      )
    ''');

    // 10. RD MONTHLY INSTALLMENTS
    // One installment per RD per month. Amounts are stored in paise.
    await db.execute('''
      CREATE TABLE rd_installments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        rd_id INTEGER NOT NULL,
        installment_month TEXT NOT NULL,
        due_date TEXT NOT NULL,
        amount_due INTEGER NOT NULL,
        amount_paid INTEGER NOT NULL DEFAULT 0,
        paid_date TEXT,
        status TEXT NOT NULL DEFAULT 'Pending'
          CHECK (status IN ('Pending', 'Paid')),
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,

        FOREIGN KEY (rd_id)
          REFERENCES recurring_deposits(id)
          ON DELETE RESTRICT,

        UNIQUE (rd_id, installment_month),

        CHECK (amount_due > 0),
        CHECK (amount_paid >= 0)
      )
    ''');

    LoggerService.info('All 10 database tables created');
  }

  /// `fd_number` is nullable: the reference number is optional in the form.
  static String _fixedDepositsSchema(String tableName) => '''
    CREATE TABLE $tableName (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      fd_name TEXT NOT NULL,
      bank_id INTEGER NOT NULL,
      fd_number TEXT,
      principal_amount INTEGER NOT NULL,
      interest_rate REAL NOT NULL,
      start_date TEXT NOT NULL,
      maturity_date TEXT NOT NULL,
      maturity_amount INTEGER NOT NULL,
      interest_payout TEXT NOT NULL,
      compounding_frequency TEXT,
      linked_savings_account_id INTEGER,
      auto_renewal INTEGER NOT NULL DEFAULT 0
        CHECK (auto_renewal IN (0, 1)),
      status TEXT NOT NULL DEFAULT 'Active'
        CHECK (
          status IN (
            'Active',
            'Matured',
            'Prematurely Closed'
          )
        ),
      notes TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,

      FOREIGN KEY (bank_id)
        REFERENCES banks(id)
        ON DELETE RESTRICT,

      FOREIGN KEY (linked_savings_account_id)
        REFERENCES savings_accounts(id)
        ON DELETE RESTRICT,

      CHECK (principal_amount > 0),
      CHECK (maturity_amount >= 0),
      CHECK (maturity_date >= start_date)
    )
  ''';

  /// `rd_number` is nullable: the reference number is optional in the form.
  static String _recurringDepositsSchema(String tableName) => '''
    CREATE TABLE $tableName (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      rd_name TEXT NOT NULL,
      bank_id INTEGER NOT NULL,
      rd_number TEXT,
      monthly_installment INTEGER NOT NULL,
      interest_rate REAL NOT NULL,
      start_date TEXT NOT NULL,
      maturity_date TEXT NOT NULL,
      maturity_amount INTEGER NOT NULL,
      installment_day INTEGER,
      linked_savings_account_id INTEGER,
      auto_debit INTEGER NOT NULL DEFAULT 0
        CHECK (auto_debit IN (0, 1)),
      status TEXT NOT NULL DEFAULT 'Active'
        CHECK (
          status IN (
            'Active',
            'Matured',
            'Closed',
            'Prematurely Closed'
          )
        ),
      notes TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,

      FOREIGN KEY (bank_id)
        REFERENCES banks(id)
        ON DELETE RESTRICT,

      FOREIGN KEY (linked_savings_account_id)
        REFERENCES savings_accounts(id)
        ON DELETE RESTRICT,

      CHECK (monthly_installment > 0),
      CHECK (maturity_amount >= 0),
      CHECK (maturity_date >= start_date),
      CHECK (
        installment_day IS NULL
        OR installment_day BETWEEN 1 AND 31
      )
    )
  ''';

  static const List<String> _fixedDepositColumns = [
    'id',
    'fd_name',
    'bank_id',
    'fd_number',
    'principal_amount',
    'interest_rate',
    'start_date',
    'maturity_date',
    'maturity_amount',
    'interest_payout',
    'compounding_frequency',
    'linked_savings_account_id',
    'auto_renewal',
    'status',
    'notes',
    'created_at',
    'updated_at',
  ];

  static const List<String> _recurringDepositColumns = [
    'id',
    'rd_name',
    'bank_id',
    'rd_number',
    'monthly_installment',
    'interest_rate',
    'start_date',
    'maturity_date',
    'maturity_amount',
    'installment_day',
    'linked_savings_account_id',
    'auto_debit',
    'status',
    'notes',
    'created_at',
    'updated_at',
  ];

  static const List<String> _fixedDepositIndexes = [
    'CREATE INDEX idx_fd_bank ON fixed_deposits(bank_id)',
    'CREATE INDEX idx_fd_maturity ON fixed_deposits(maturity_date)',
  ];

  static const List<String> _recurringDepositIndexes = [
    'CREATE INDEX idx_rd_bank ON recurring_deposits(bank_id)',
    'CREATE INDEX idx_rd_maturity ON recurring_deposits(maturity_date)',
  ];

  static Future<void> _createIndexes(Database db) async {
    const statements = [
      // Bank lookups
      'CREATE INDEX idx_banks_name ON banks(bank_name)',
      'CREATE INDEX idx_banks_ifsc ON banks(ifsc_code)',

      // Savings account lookups
      'CREATE INDEX idx_savings_bank ON savings_accounts(bank_id)',
      'CREATE INDEX idx_savings_status ON savings_accounts(status)',
      'CREATE INDEX idx_savings_holders_user '
          'ON savings_account_holders(user_id)',

      // Monthly balance history
      'CREATE INDEX idx_balance_history_month '
          'ON account_balance_history(month)',

      // Fixed deposits
      ..._fixedDepositIndexes,
      'CREATE INDEX idx_fd_holders_user ON fd_holders(user_id)',

      // Recurring deposits
      ..._recurringDepositIndexes,
      'CREATE INDEX idx_rd_holders_user ON rd_holders(user_id)',

      // RD installments
      'CREATE INDEX idx_rd_installments_month '
          'ON rd_installments(installment_month)',
      'CREATE INDEX idx_rd_installments_due_date '
          'ON rd_installments(due_date)',
    ];

    for (final statement in statements) {
      await db.execute(statement);
    }

    LoggerService.info('Database indexes created');
  }
}
