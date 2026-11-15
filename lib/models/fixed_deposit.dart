
enum FixedDepositStatus {
  active('Active'),
  matured('Matured'),
  prematurelyClosed('Prematurely Closed');

  final String databaseValue;

  const FixedDepositStatus(this.databaseValue);

  static FixedDepositStatus fromDatabase(String value) {
    return FixedDepositStatus.values.firstWhere(
      (status) => status.databaseValue == value,
      orElse: () => FixedDepositStatus.active,
    );
  }
}

class FixedDeposit {
  final int? id;
  final String fdName;
  final int bankId;
  final String? fdNumber;

  // Monetary amounts are stored in paise.
  final int principalAmount;
  final double interestRate;

  final DateTime startDate;
  final DateTime maturityDate;
  final int maturityAmount;

  final String interestPayout;
  final String? compoundingFrequency;

  final int? linkedSavingsAccountId;
  final bool autoRenewal;

  final FixedDepositStatus status;
  final String? notes;

  final String createdAt;
  final String updatedAt;

  const FixedDeposit({
    this.id,
    required this.fdName,
    required this.bankId,
    this.fdNumber,
    required this.principalAmount,
    required this.interestRate,
    required this.startDate,
    required this.maturityDate,
    required this.maturityAmount,
    required this.interestPayout,
    this.compoundingFrequency,
    this.linkedSavingsAccountId,
    this.autoRenewal = false,
    this.status = FixedDepositStatus.active,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isActive => status == FixedDepositStatus.active;

  bool get isMatured => status == FixedDepositStatus.matured;

  factory FixedDeposit.fromMap(Map<String, dynamic> map) {
    return FixedDeposit(
      id: map['id'] as int?,
      fdName: map['fd_name'] as String,
      bankId: map['bank_id'] as int,
      fdNumber: map['fd_number'] as String?,
      principalAmount: map['principal_amount'] as int,
      interestRate: (map['interest_rate'] as num).toDouble(),
      startDate: DateTime.parse(map['start_date'] as String),
      maturityDate: DateTime.parse(map['maturity_date'] as String),
      maturityAmount: map['maturity_amount'] as int,
      interestPayout: map['interest_payout'] as String,
      compoundingFrequency: map['compounding_frequency'] as String?,
      linkedSavingsAccountId:
          map['linked_savings_account_id'] as int?,
      autoRenewal: (map['auto_renewal'] as int) == 1,
      status: FixedDepositStatus.fromDatabase(
        map['status'] as String,
      ),
      notes: map['notes'] as String?,
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'fd_name': fdName,
      'bank_id': bankId,
      'fd_number': fdNumber,
      'principal_amount': principalAmount,
      'interest_rate': interestRate,
      'start_date': startDate.toIso8601String(),
      'maturity_date': maturityDate.toIso8601String(),
      'maturity_amount': maturityAmount,
      'interest_payout': interestPayout,
      'compounding_frequency': compoundingFrequency,
      'linked_savings_account_id': linkedSavingsAccountId,
      'auto_renewal': autoRenewal ? 1 : 0,
      'status': status.databaseValue,
      'notes': notes,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}
