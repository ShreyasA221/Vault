
import '../app/services/date_time_service.dart';

/// When the bank pays out the interest.
enum InterestPayout {
  onMaturity('On Maturity', 'On maturity'),
  monthly('Monthly', 'Monthly'),
  quarterly('Quarterly', 'Quarterly'),
  halfYearly('Half-yearly', 'Half-yearly'),
  yearly('Yearly', 'Yearly');

  final String databaseValue;
  final String label;

  const InterestPayout(this.databaseValue, this.label);

  static InterestPayout fromDatabase(String value) {
    return InterestPayout.values.firstWhere(
      (payout) => payout.databaseValue == value,
      orElse: () => InterestPayout.onMaturity,
    );
  }

  static Map<InterestPayout, String> get options => {
        for (final payout in InterestPayout.values) payout: payout.label,
      };
}

/// How often interest is added to the principal.
///
/// [notApplicable] stores NULL, which is what simple interest deposits hold.
enum CompoundingFrequency {
  notApplicable(null, 'Not applicable'),
  monthly('Monthly', 'Monthly'),
  quarterly('Quarterly', 'Quarterly'),
  halfYearly('Half-yearly', 'Half-yearly'),
  yearly('Yearly', 'Yearly');

  final String? databaseValue;
  final String label;

  const CompoundingFrequency(this.databaseValue, this.label);

  static CompoundingFrequency fromDatabase(String? value) {
    return CompoundingFrequency.values.firstWhere(
      (frequency) => frequency.databaseValue == value,
      orElse: () => CompoundingFrequency.notApplicable,
    );
  }

  static Map<CompoundingFrequency, String> get options => {
        for (final frequency in CompoundingFrequency.values)
          frequency: frequency.label,
      };
}

enum FixedDepositStatus {
  active('Active', 'Active'),
  matured('Matured', 'Matured'),
  prematurelyClosed('Prematurely Closed', 'Prematurely closed');

  final String databaseValue;
  final String label;

  const FixedDepositStatus(this.databaseValue, this.label);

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

  final InterestPayout interestPayout;
  final CompoundingFrequency compoundingFrequency;

  final int? linkedSavingsAccountId;
  final bool autoRenewal;

  final FixedDepositStatus status;

  /// The day a prematurely closed deposit was actually closed. Interest
  /// estimates stop here instead of at [maturityDate].
  final DateTime? closedOn;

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
    this.compoundingFrequency = CompoundingFrequency.notApplicable,
    this.linkedSavingsAccountId,
    this.autoRenewal = false,
    this.status = FixedDepositStatus.active,
    this.closedOn,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isActive => status == FixedDepositStatus.active;

  bool get isMatured => status == FixedDepositStatus.matured;

  /// The last day this deposit earns interest: its closing date when it was
  /// closed early, its maturity date otherwise.
  DateTime get interestEndDate {
    final closed = closedOn;

    if (status == FixedDepositStatus.prematurelyClosed &&
        closed != null &&
        closed.isBefore(maturityDate)) {
      return closed;
    }

    return maturityDate;
  }

  factory FixedDeposit.fromMap(Map<String, dynamic> map) {
    return FixedDeposit(
      id: map['id'] as int?,
      fdName: map['fd_name'] as String,
      bankId: map['bank_id'] as int,
      fdNumber: map['fd_number'] as String?,
      principalAmount: map['principal_amount'] as int,
      interestRate: (map['interest_rate'] as num).toDouble(),
      startDate: DateTimeService.require(map['start_date'] as String),
      maturityDate: DateTimeService.require(map['maturity_date'] as String),
      maturityAmount: map['maturity_amount'] as int,
      interestPayout: InterestPayout.fromDatabase(
        map['interest_payout'] as String,
      ),
      compoundingFrequency: CompoundingFrequency.fromDatabase(
        map['compounding_frequency'] as String?,
      ),
      linkedSavingsAccountId:
          map['linked_savings_account_id'] as int?,
      autoRenewal: (map['auto_renewal'] as int) == 1,
      status: FixedDepositStatus.fromDatabase(
        map['status'] as String,
      ),
      closedOn: DateTimeService.parse(map['closed_on'] as String?),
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
      'start_date': DateTimeService.store(startDate),
      'maturity_date': DateTimeService.store(maturityDate),
      'maturity_amount': maturityAmount,
      'interest_payout': interestPayout.databaseValue,
      'compounding_frequency': compoundingFrequency.databaseValue,
      'linked_savings_account_id': linkedSavingsAccountId,
      'auto_renewal': autoRenewal ? 1 : 0,
      'status': status.databaseValue,
      'closed_on': DateTimeService.storeNullable(closedOn),
      'notes': notes,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}
