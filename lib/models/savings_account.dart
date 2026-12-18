import '../app/services/date_time_service.dart';

/// What kind of bank account this is.
///
/// [databaseValue] is what goes in the `account_type` column; [label] is what
/// the user sees. Keep the two apart so wording can change without a
/// migration.
///
/// PPF, EPF and insurance live in Investments now. Their old values stay so
/// an account saved with one still reads back as itself, but they are no
/// longer offered for new accounts.
enum SavingsAccountType {
  savings('Savings', 'Savings'),
  current('Current', 'Current'),
  other('Other', 'Other'),
  ppf('PPF', 'PPF', legacy: true),
  epf('EPF', 'EPF', legacy: true),
  lic('LIC', 'LIC', legacy: true);

  final String databaseValue;
  final String label;
  final bool legacy;

  const SavingsAccountType(
    this.databaseValue,
    this.label, {
    this.legacy = false,
  });

  static SavingsAccountType fromDatabase(String value) {
    return SavingsAccountType.values.firstWhere(
      (type) => type.databaseValue == value,
      orElse: () => SavingsAccountType.other,
    );
  }

  /// Options for a dropdown. [current] is included even when it is a legacy
  /// type, so editing an old account does not lose its type.
  static Map<SavingsAccountType, String> optionsFor(
    SavingsAccountType current,
  ) =>
      {
        for (final type in SavingsAccountType.values)
          if (!type.legacy || type == current) type: type.label,
      };
}

/// Whether an account is still in use.
///
/// The `savings_accounts` table has a CHECK constraint on these exact
/// values, so [databaseValue] must stay in step with the schema.
enum SavingsAccountStatus {
  active('Active', 'Active'),
  closed('Closed', 'Closed');

  final String databaseValue;
  final String label;

  const SavingsAccountStatus(this.databaseValue, this.label);

  static SavingsAccountStatus fromDatabase(String? value) {
    return SavingsAccountStatus.values.firstWhere(
      (status) => status.databaseValue == value,
      orElse: () => SavingsAccountStatus.active,
    );
  }
}

class SavingsAccount {
  final int? id;
  final String accountName;
  final int bankId;
  final String accountNumber;
  final SavingsAccountType accountType;
  final DateTime? openedOn;
  final DateTime? closedOn;
  final SavingsAccountStatus status;
  final double? interestRate;
  final String? notes;
  final String createdAt;
  final String updatedAt;

  const SavingsAccount({
    this.id,
    required this.accountName,
    required this.bankId,
    required this.accountNumber,
    required this.accountType,
    this.openedOn,
    this.closedOn,
    this.status = SavingsAccountStatus.active,
    this.interestRate,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isActive => status == SavingsAccountStatus.active;

  /// The account number with all but the last four digits hidden.
  String get maskedAccountNumber {
    final trimmed = accountNumber.trim();

    if (trimmed.length <= 4) return trimmed;

    return '••••${trimmed.substring(trimmed.length - 4)}';
  }

  factory SavingsAccount.fromMap(Map<String, dynamic> map) {
    return SavingsAccount(
      id: map['id'] as int?,
      accountName: map['account_name'] as String,
      bankId: map['bank_id'] as int,
      accountNumber: map['account_number'] as String,
      accountType: SavingsAccountType.fromDatabase(
        map['account_type'] as String,
      ),
      openedOn: DateTimeService.parse(map['opened_on'] as String?),
      closedOn: DateTimeService.parse(map['closed_on'] as String?),
      status: SavingsAccountStatus.fromDatabase(map['status'] as String?),
      interestRate: map['interest_rate'] == null
          ? null
          : (map['interest_rate'] as num).toDouble(),
      notes: map['notes'] as String?,
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'account_name': accountName,
      'bank_id': bankId,
      'account_number': accountNumber,
      'account_type': accountType.databaseValue,
      'opened_on': DateTimeService.storeNullable(openedOn),
      'closed_on': DateTimeService.storeNullable(closedOn),
      'status': status.databaseValue,
      'interest_rate': interestRate,
      'notes': notes,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }

  SavingsAccount copyWith({
    int? id,
    String? accountName,
    int? bankId,
    String? accountNumber,
    SavingsAccountType? accountType,
    DateTime? openedOn,
    DateTime? closedOn,
    SavingsAccountStatus? status,
    double? interestRate,
    String? notes,
    String? createdAt,
    String? updatedAt,

    /// Clears [closedOn], since passing null for it keeps the current value.
    bool clearClosedOn = false,
  }) {
    return SavingsAccount(
      id: id ?? this.id,
      accountName: accountName ?? this.accountName,
      bankId: bankId ?? this.bankId,
      accountNumber: accountNumber ?? this.accountNumber,
      accountType: accountType ?? this.accountType,
      openedOn: openedOn ?? this.openedOn,
      closedOn: clearClosedOn ? null : (closedOn ?? this.closedOn),
      status: status ?? this.status,
      interestRate: interestRate ?? this.interestRate,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
