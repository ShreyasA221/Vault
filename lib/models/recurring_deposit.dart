
import '../app/services/date_time_service.dart';

enum RecurringDepositStatus {
  active('Active', 'Active'),
  matured('Matured', 'Matured'),
  closed('Closed', 'Closed'),
  prematurelyClosed('Prematurely Closed', 'Prematurely closed');

  final String databaseValue;
  final String label;

  const RecurringDepositStatus(this.databaseValue, this.label);

  static RecurringDepositStatus fromDatabase(String value) {
    return RecurringDepositStatus.values.firstWhere(
      (status) => status.databaseValue == value,
      orElse: () => RecurringDepositStatus.active,
    );
  }
}

enum RDInstallmentStatus {
  pending('Pending', 'Pending'),
  paid('Paid', 'Paid');

  final String databaseValue;
  final String label;

  const RDInstallmentStatus(this.databaseValue, this.label);

  static RDInstallmentStatus fromDatabase(String value) {
    return RDInstallmentStatus.values.firstWhere(
      (status) => status.databaseValue == value,
      orElse: () => RDInstallmentStatus.pending,
    );
  }
}

class RecurringDeposit {
  final int? id;
  final String rdName;
  final int bankId;
  final String? rdNumber;

  // Monetary amounts are stored in paise.
  final int monthlyInstallment;
  final double interestRate;

  final DateTime startDate;
  final DateTime maturityDate;
  final int maturityAmount;

  final int? installmentDay;
  final int? linkedSavingsAccountId;
  final bool autoDebit;

  final RecurringDepositStatus status;

  /// The day a prematurely closed deposit was actually closed. Interest
  /// estimates stop here instead of at [maturityDate].
  final DateTime? closedOn;

  final String? notes;

  final String createdAt;
  final String updatedAt;

  const RecurringDeposit({
    this.id,
    required this.rdName,
    required this.bankId,
    this.rdNumber,
    required this.monthlyInstallment,
    required this.interestRate,
    required this.startDate,
    required this.maturityDate,
    required this.maturityAmount,
    this.installmentDay,
    this.linkedSavingsAccountId,
    this.autoDebit = false,
    this.status = RecurringDepositStatus.active,
    this.closedOn,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isActive => status == RecurringDepositStatus.active;

  bool get isMatured => status == RecurringDepositStatus.matured;

  /// The last day this deposit earns interest: its closing date when it was
  /// closed early, its maturity date otherwise.
  DateTime get interestEndDate {
    final closed = closedOn;

    if (status == RecurringDepositStatus.prematurelyClosed &&
        closed != null &&
        closed.isBefore(maturityDate)) {
      return closed;
    }

    return maturityDate;
  }

  factory RecurringDeposit.fromMap(Map<String, dynamic> map) {
    return RecurringDeposit(
      id: map['id'] as int?,
      rdName: map['rd_name'] as String,
      bankId: map['bank_id'] as int,
      rdNumber: map['rd_number'] as String?,
      monthlyInstallment: map['monthly_installment'] as int,
      interestRate: (map['interest_rate'] as num).toDouble(),
      startDate: DateTimeService.require(map['start_date'] as String),
      maturityDate: DateTimeService.require(map['maturity_date'] as String),
      maturityAmount: map['maturity_amount'] as int,
      installmentDay: map['installment_day'] as int?,
      linkedSavingsAccountId:
          map['linked_savings_account_id'] as int?,
      autoDebit: (map['auto_debit'] as int) == 1,
      status: RecurringDepositStatus.fromDatabase(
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
      'rd_name': rdName,
      'bank_id': bankId,
      'rd_number': rdNumber,
      'monthly_installment': monthlyInstallment,
      'interest_rate': interestRate,
      'start_date': DateTimeService.store(startDate),
      'maturity_date': DateTimeService.store(maturityDate),
      'maturity_amount': maturityAmount,
      'installment_day': installmentDay,
      'linked_savings_account_id': linkedSavingsAccountId,
      'auto_debit': autoDebit ? 1 : 0,
      'status': status.databaseValue,
      'closed_on': DateTimeService.storeNullable(closedOn),
      'notes': notes,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }

  RecurringDeposit copyWithId(int newId) {
  return RecurringDeposit(
    id: newId,
    rdName: rdName,
    bankId: bankId,
    rdNumber: rdNumber,
    monthlyInstallment: monthlyInstallment,
    interestRate: interestRate,
    startDate: startDate,
    maturityDate: maturityDate,
    maturityAmount: maturityAmount,
    installmentDay: installmentDay,
    linkedSavingsAccountId: linkedSavingsAccountId,
    autoDebit: autoDebit,
    status: status,
    closedOn: closedOn,
    notes: notes,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}
}

class RDInstallment {
  final int? id;
  final int rdId;
  final String installmentMonth;
  final DateTime dueDate;

  // Monetary amounts are stored in paise.
  final int amountDue;
  final DateTime? paidDate;

  final RDInstallmentStatus status;

  /// Set when an auto-debit installment was marked unpaid by hand: the bank
  /// did not take it, so it must not be settled automatically again.
  final bool missedFlag;

  final String? notes;

  final String createdAt;
  final String updatedAt;

  const RDInstallment({
    this.id,
    required this.rdId,
    required this.installmentMonth,
    required this.dueDate,
    required this.amountDue,
    this.paidDate,
    this.status = RDInstallmentStatus.pending,
    this.missedFlag = false,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isPaid => status == RDInstallmentStatus.paid;

  bool get isMissed {
    if (isPaid) return false;

    return DateTimeService.isBeforeToday(dueDate);
  }

  factory RDInstallment.fromMap(Map<String, dynamic> map) {
    return RDInstallment(
      id: map['id'] as int?,
      rdId: map['rd_id'] as int,
      installmentMonth: map['installment_month'] as String,
      dueDate: DateTimeService.require(map['due_date'] as String),
      amountDue: map['amount_due'] as int,
      paidDate: DateTimeService.parse(map['paid_date'] as String?),
      status: RDInstallmentStatus.fromDatabase(
        map['status'] as String,
      ),
      missedFlag: ((map['missed'] as int?) ?? 0) == 1,
      notes: map['notes'] as String?,
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'rd_id': rdId,
      'missed': missedFlag ? 1 : 0,
      'installment_month': installmentMonth,
      'due_date': DateTimeService.store(dueDate),
      'amount_due': amountDue,
      'amount_paid': isPaid ? amountDue : 0,
      'paid_date': DateTimeService.storeNullable(paidDate),
      'status': status.databaseValue,
      'notes': notes,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}

/// Where an RD stands today, worked out from its installments.
class RecurringDepositProgress {
  final int totalCount;
  final int paidCount;

  /// Paise paid in so far.
  final int paidAmount;

  /// Installments past their due date and still unpaid.
  final int missedCount;

  /// The first unpaid installment, missed or upcoming.
  final DateTime? nextDueDate;
  final int? nextDueAmount;

  const RecurringDepositProgress({
    required this.totalCount,
    required this.paidCount,
    required this.paidAmount,
    required this.missedCount,
    this.nextDueDate,
    this.nextDueAmount,
  });

  static const empty = RecurringDepositProgress(
    totalCount: 0,
    paidCount: 0,
    paidAmount: 0,
    missedCount: 0,
  );

  bool get isComplete => totalCount > 0 && paidCount >= totalCount;
}

/// An installment someone has to act on, with the deposit it belongs to.
class DueInstallment {
  final RDInstallment installment;
  final RecurringDeposit deposit;

  const DueInstallment({required this.installment, required this.deposit});
}
