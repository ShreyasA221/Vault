
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../app/services/backup_service.dart';
import '../app/services/date_time_service.dart';
import '../app/services/logger_service.dart';
import '../app/services/rd_schedule.dart';
import '../app/services/vault_paths.dart';

class DatabaseService {
  Database? _database;
  String? _databasePath;

  /// The open in progress, so concurrent callers share one connection and
  /// one launch backup instead of racing to open the file twice.
  Future<Database>? _opening;

  /// Bump this and add a branch to [_onUpgrade] for every schema change.
  ///
  /// v1 - initial schema.
  /// v2 - fixed_deposits.fd_number and recurring_deposits.rd_number made
  ///      nullable, matching the models and the "optional" form fields.
  /// v3 - fixed_deposits.closed_on and recurring_deposits.closed_on, so a
  ///      premature closure stops interest on the day it happened; and RD
  ///      schedules trimmed to one installment per month of the term; and
  ///      banks.ifsc_code made optional.
  /// v4 - investments (PPF, EPF, insurance, gold and silver) and their
  ///      holders; app_settings for values such as metal rates, kept in the
  ///      database so backups carry them; rd_installments.missed, so an
  ///      auto-debit installment the bank did not take stays unpaid.
  static const int databaseVersion = 4;

  /// Path of the open database, or null before it has been opened.
  String? get databasePath => _databasePath;

  /// Whether the database is currently open.
  bool get isOpen => _database != null;

  Future<Database> get database {
    final open = _database;

    if (open != null) return Future.value(open);

    return _opening ??= _open().whenComplete(() => _opening = null);
  }

  Future<Database> _open() async {
    final dbPath = await VaultPaths.databaseFile();
    final backupDirectory = await VaultPaths.backupDirectory();

    _databasePath = dbPath;

    // Taken while the database is still closed, so the copy is consistent.
    await BackupService(
      databasePath: dbPath,
      backupDirectoryPath: backupDirectory.path,
      maxSchemaVersion: databaseVersion,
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
    // Let an open in progress finish, so it is the one that gets closed.
    final opening = _opening;

    if (opening != null) {
      try {
        await opening;
      } catch (_) {
        // Nothing was opened, so there is nothing to close.
      }
    }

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
    await db.execute(_rdInstallmentsMissedColumn);
    await _createV4Tables(db);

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

    if (oldVersion < 3) {
      await _upgradeToV3(db);
    }

    if (oldVersion < 4) {
      await _upgradeToV4(db);
    }

    // Foreign keys were off for the upgrade, so nothing checked them.
    final orphans = await db.rawQuery('PRAGMA foreign_key_check');

    if (orphans.isNotEmpty) {
      LoggerService.warning(
        'Foreign key check found ${orphans.length} orphaned row(s) after '
        'upgrade: $orphans',
      );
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

  /// Adds investments, app settings and the RD missed flag.
  static Future<void> _upgradeToV4(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info(rd_installments)');

    if (!columns.any((c) => c['name'] == 'missed')) {
      await db.execute(_rdInstallmentsMissedColumn);
    }

    await _createV4Tables(db);
  }

  static const String _rdInstallmentsMissedColumn =
      'ALTER TABLE rd_installments '
      'ADD COLUMN missed INTEGER NOT NULL DEFAULT 0';

  /// Tables added in v4, shared by a fresh install and the upgrade.
  static Future<void> _createV4Tables(Database db) async {
    // 11. INVESTMENTS
    // PPF, EPF, insurance policies and gold or silver, in one table: they
    // share a holder, a value and a lock-in, and only a few fields each are
    // specific to one kind. Amounts are in paise.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS investments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kind TEXT NOT NULL
          CHECK (kind IN ('PPF', 'EPF', 'Insurance', 'Metal')),
        name TEXT NOT NULL,
        institution TEXT,
        reference_number TEXT,
        start_date TEXT,
        maturity_date TEXT,
        current_value INTEGER,
        value_as_of TEXT,
        premium_amount INTEGER,
        premium_frequency TEXT,
        next_premium_date TEXT,
        sum_assured INTEGER,
        maturity_amount INTEGER,
        metal TEXT,
        purity TEXT,
        weight_grams REAL,
        purchase_amount INTEGER,
        status TEXT NOT NULL DEFAULT 'Active'
          CHECK (status IN ('Active', 'Closed')),
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,

        CHECK (current_value IS NULL OR current_value >= 0),
        CHECK (premium_amount IS NULL OR premium_amount > 0),
        CHECK (weight_grams IS NULL OR weight_grams > 0)
      )
    ''');

    // 12. INVESTMENT HOLDERS
    await db.execute('''
      CREATE TABLE IF NOT EXISTS investment_holders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        investment_id INTEGER NOT NULL,
        user_id INTEGER NOT NULL,

        FOREIGN KEY (investment_id)
          REFERENCES investments(id)
          ON DELETE CASCADE,

        FOREIGN KEY (user_id)
          REFERENCES app_users(id)
          ON DELETE RESTRICT,

        UNIQUE (investment_id, user_id)
      )
    ''');

    // 13. APP SETTINGS
    // Small values that belong with the data, e.g. the gold rate.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_investments_kind ON investments(kind)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_investment_holders_user '
      'ON investment_holders(user_id)',
    );
  }

  /// Adds the deposit closing dates and trims RD schedules.
  static Future<void> _upgradeToV3(Database db) async {
    for (final table in const ['fixed_deposits', 'recurring_deposits']) {
      final columns = await db.rawQuery('PRAGMA table_info($table)');
      final hasClosedOn = columns.any((c) => c['name'] == 'closed_on');

      // A v1 database rebuilt by the v2 step already has the column.
      if (!hasClosedOn) {
        await db.execute('ALTER TABLE $table ADD COLUMN closed_on TEXT');
      }

      // The closing day was never recorded, so the last edit is the best
      // available guess for deposits already closed early.
      await db.rawUpdate(
        "UPDATE $table "
        "SET closed_on = substr(updated_at, 1, 10) || 'T00:00:00.000' "
        "WHERE status = 'Prematurely Closed' AND closed_on IS NULL",
      );
    }

    await _trimRecurringDepositSchedules(db);

    // Makes the IFSC code optional. Same rebuild as v2; foreign keys are off
    // for the upgrade, so dropping the old table cascades nothing.
    await db.execute('PRAGMA legacy_alter_table = ON');

    try {
      await _rebuild(
        db,
        table: 'banks',
        createTable: _banksSchema,
        columns: _bankColumns,
        nullableColumn: 'ifsc_code',
        indexes: _bankIndexes,
      );
    } finally {
      await db.execute('PRAGMA legacy_alter_table = OFF');
    }
  }

  /// Older versions generated an installment for the maturity month too, one
  /// more than the term. Unpaid installments outside the schedule go; paid
  /// ones are left alone so no record of money paid is lost.
  static Future<void> _trimRecurringDepositSchedules(Database db) async {
    final deposits = await db.query(
      'recurring_deposits',
      columns: ['id', 'start_date', 'maturity_date', 'installment_day'],
    );

    var removed = 0;

    for (final row in deposits) {
      final start = DateTimeService.parse(row['start_date'] as String?);
      final maturity = DateTimeService.parse(row['maturity_date'] as String?);

      if (start == null || maturity == null) continue;

      final months = RecurringDepositSchedule.build(
        startDate: start,
        maturityDate: maturity,
        installmentDay: row['installment_day'] as int?,
      ).map((slot) => slot.month).toList();

      final placeholders = List.filled(months.length, '?').join(', ');

      removed += await db.delete(
        'rd_installments',
        where: 'rd_id = ? AND status = ? '
            'AND installment_month NOT IN ($placeholders)',
        whereArgs: [row['id'], 'Pending', ...months],
      );
    }

    LoggerService.info('Removed $removed surplus RD installment(s)');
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
    await db.execute(_banksSchema('banks'));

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

  /// The IFSC code is optional: few people have it to hand when adding a
  /// deposit. SQLite lets any number of rows share a NULL under UNIQUE, so
  /// codes that are entered still cannot repeat. The branch may be blank.
  static String _banksSchema(String tableName) => '''
    CREATE TABLE $tableName (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      bank_name TEXT NOT NULL,
      short_name TEXT NOT NULL,
      branch_name TEXT NOT NULL DEFAULT '',
      ifsc_code TEXT COLLATE NOCASE UNIQUE,
      notes TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
  ''';

  static const List<String> _bankColumns = [
    'id',
    'bank_name',
    'short_name',
    'branch_name',
    'ifsc_code',
    'notes',
    'created_at',
    'updated_at',
  ];

  static const List<String> _bankIndexes = [
    'CREATE INDEX idx_banks_name ON banks(bank_name)',
    'CREATE INDEX idx_banks_ifsc ON banks(ifsc_code)',
  ];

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
      closed_on TEXT,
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
      closed_on TEXT,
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

  /// The columns the v2 rebuild copies. These are the v1 columns: later
  /// columns such as `closed_on` are added by their own upgrade step, so these
  /// lists must not grow.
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
      ..._bankIndexes,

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
