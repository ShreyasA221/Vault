
import 'dart:io';

import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../app/services/logger_service.dart';

class DatabaseService {
  Database? _database;

  static const int _databaseVersion = 1;

  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }

    final appDataPath = Platform.environment['APPDATA'];

    if (appDataPath == null) {
      throw Exception('Could not locate Windows AppData directory');
    }

    final vaultDirectory = Directory(join(appDataPath, 'Vault'));

    if (!await vaultDirectory.exists()) {
      await vaultDirectory.create(recursive: true);
    }

    final dbPath = join(vaultDirectory.path, 'vault.db');

    LoggerService.info('Opening database: $dbPath');

    try {
      _database = await databaseFactory.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: _databaseVersion,

          onConfigure: (db) async {
            await db.execute('PRAGMA foreign_keys = ON');
          },

          onCreate: (db, version) async {
            LoggerService.info('Creating Vault database schema');

            await _createTables(db);
            await _createIndexes(db);

            LoggerService.info('Vault database schema created');
          },
        ),
      );

      LoggerService.info('Database connected successfully');

      return _database!;
    } catch (e, stackTrace) {
      LoggerService.error(
        'Database connection failed',
        e,
        stackTrace,
      );

      rethrow;
    }
  }

  Future<void> _createTables(Database db) async {
    // ---------------------------------------------------------
    // 1. FAMILY MEMBERS
    // ---------------------------------------------------------

    await db.execute('''
      CREATE TABLE app_users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    // ---------------------------------------------------------
    // 2. BANKS AND BRANCHES
    // Each branch is stored as a separate bank record.
    // ---------------------------------------------------------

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

    // ---------------------------------------------------------
    // 3. SAVINGS ACCOUNTS
    // ---------------------------------------------------------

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

    // ---------------------------------------------------------
    // 4. SAVINGS ACCOUNT HOLDERS
    // Supports joint ownership.
    // ---------------------------------------------------------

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

    // ---------------------------------------------------------
    // 5. MONTHLY SAVINGS ACCOUNT BALANCE HISTORY
    // One snapshot per account per month.
    // Balance is stored in paise.
    // ---------------------------------------------------------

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

    // ---------------------------------------------------------
    // 6. FIXED DEPOSITS
    // ---------------------------------------------------------

    await db.execute('''
      CREATE TABLE fixed_deposits (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        fd_name TEXT NOT NULL,
        bank_id INTEGER NOT NULL,
        fd_number TEXT NOT NULL,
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
    ''');

    // ---------------------------------------------------------
    // 7. FIXED DEPOSIT HOLDERS
    // ---------------------------------------------------------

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

    // ---------------------------------------------------------
    // 8. RECURRING DEPOSITS
    // ---------------------------------------------------------

    await db.execute('''
      CREATE TABLE recurring_deposits (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        rd_name TEXT NOT NULL,
        bank_id INTEGER NOT NULL,
        rd_number TEXT NOT NULL,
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
    ''');

    // ---------------------------------------------------------
    // 9. RECURRING DEPOSIT HOLDERS
    // ---------------------------------------------------------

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

    // ---------------------------------------------------------
    // 10. RD MONTHLY INSTALLMENTS
    // One installment per RD per month.
    // Amounts are stored in paise.
    // ---------------------------------------------------------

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

  Future<void> _createIndexes(Database db) async {
    // Bank lookups
    await db.execute('''
      CREATE INDEX idx_banks_name
      ON banks(bank_name)
    ''');

    await db.execute('''
      CREATE INDEX idx_banks_ifsc
      ON banks(ifsc_code)
    ''');

    // Savings account lookups
    await db.execute('''
      CREATE INDEX idx_savings_bank
      ON savings_accounts(bank_id)
    ''');

    await db.execute('''
      CREATE INDEX idx_savings_status
      ON savings_accounts(status)
    ''');

    await db.execute('''
      CREATE INDEX idx_savings_holders_user
      ON savings_account_holders(user_id)
    ''');

    // Monthly balance history
    await db.execute('''
      CREATE INDEX idx_balance_history_month
      ON account_balance_history(month)
    ''');

    // Fixed deposits
    await db.execute('''
      CREATE INDEX idx_fd_bank
      ON fixed_deposits(bank_id)
    ''');

    await db.execute('''
      CREATE INDEX idx_fd_maturity
      ON fixed_deposits(maturity_date)
    ''');

    await db.execute('''
      CREATE INDEX idx_fd_holders_user
      ON fd_holders(user_id)
    ''');

    // Recurring deposits
    await db.execute('''
      CREATE INDEX idx_rd_bank
      ON recurring_deposits(bank_id)
    ''');

    await db.execute('''
      CREATE INDEX idx_rd_maturity
      ON recurring_deposits(maturity_date)
    ''');

    await db.execute('''
      CREATE INDEX idx_rd_holders_user
      ON rd_holders(user_id)
    ''');

    // RD installments
    await db.execute('''
      CREATE INDEX idx_rd_installments_month
      ON rd_installments(installment_month)
    ''');

    await db.execute('''
      CREATE INDEX idx_rd_installments_due_date
      ON rd_installments(due_date)
    ''');

    LoggerService.info('Database indexes created');
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;

    LoggerService.info('Database connection closed');
  }
}
