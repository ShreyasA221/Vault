# Vault

An offline Windows desktop app for tracking a family's bank accounts, fixed
deposits and recurring deposits. All data lives in a local SQLite database;
nothing is sent anywhere.

## Running

```
flutter pub get
flutter run -d windows
```

## Where your data lives

| What | Path |
| --- | --- |
| Database | `%APPDATA%\Vault\vault.db` |
| Backups | `%APPDATA%\Vault\backups\` |

Vault backs the database up automatically each day when it starts, keeps the
five most recent copies, and can restore any of them from **Settings ->
Backup and restore**. Restoring saves a copy of the current database first, so
it can be undone.

## Layout

| Folder | Holds |
| --- | --- |
| `lib/models` | Plain data classes with `fromMap` / `toMap` |
| `lib/database` | Schema, migrations, connection |
| `lib/data/repositories` | All SQL |
| `lib/data/providers` | Riverpod state on top of the repositories |
| `lib/features` | One folder per screen |
| `lib/app/services` | Dates, logging, backups, paths |

## Conventions

- Money is stored as **integer paise**, never as a double.
- Every date and time goes through `DateTimeService` - nothing calls
  `DateTime.now()` or formats a date by hand.
- Schema changes need a bump to `DatabaseService.databaseVersion` and a branch
  in `_onUpgrade`.
