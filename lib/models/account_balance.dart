import '../app/services/date_time_service.dart';

/// A balance recorded against a savings account for one month.
///
/// The `account_balance_history` table holds at most one row per account per
/// month, so re-recording within the same month updates that row. The most
/// recent row for an account is treated as its current balance.
class AccountBalance {
  final int? id;
  final int savingsAccountId;

  /// Stored in paise, like every other amount in Vault.
  final int balance;

  /// `yyyy-MM`, the month this balance describes.
  final String month;

  /// The day the balance was actually read off the statement.
  final DateTime recordedDate;

  final String? notes;
  final String createdAt;
  final String updatedAt;

  const AccountBalance({
    this.id,
    required this.savingsAccountId,
    required this.balance,
    required this.month,
    required this.recordedDate,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  /// The first day of [month], for sorting and display.
  DateTime get monthStart {
    final parts = month.split('-');

    return DateTime(int.parse(parts[0]), int.parse(parts[1]));
  }

  factory AccountBalance.fromMap(Map<String, dynamic> map) {
    return AccountBalance(
      id: map['id'] as int?,
      savingsAccountId: map['savings_account_id'] as int,
      balance: map['balance'] as int,
      month: map['month'] as String,
      recordedDate: DateTimeService.require(map['recorded_date'] as String),
      notes: map['notes'] as String?,
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'savings_account_id': savingsAccountId,
      'balance': balance,
      'month': month,
      'recorded_date': DateTimeService.store(recordedDate),
      'notes': notes,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}
