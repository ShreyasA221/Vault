
class SavingsAccount {
  final int? id;
  final String accountName;
  final int bankId;
  final String accountNumber;
  final String accountType;
  final DateTime? openedOn;
  final DateTime? closedOn;
  final String status;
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
    this.status = 'Active',
    this.interestRate,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isActive => status == 'Active';

  factory SavingsAccount.fromMap(Map<String, dynamic> map) {
    return SavingsAccount(
      id: map['id'] as int?,
      accountName: map['account_name'] as String,
      bankId: map['bank_id'] as int,
      accountNumber: map['account_number'] as String,
      accountType: map['account_type'] as String,
      openedOn: map['opened_on'] != null
          ? DateTime.parse(map['opened_on'] as String)
          : null,
      closedOn: map['closed_on'] != null
          ? DateTime.parse(map['closed_on'] as String)
          : null,
      status: map['status'] as String? ?? 'Active',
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
      'account_type': accountType,
      'opened_on': openedOn?.toIso8601String(),
      'closed_on': closedOn?.toIso8601String(),
      'status': status,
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
    String? accountType,
    DateTime? openedOn,
    DateTime? closedOn,
    String? status,
    double? interestRate,
    String? notes,
    String? createdAt,
    String? updatedAt,
  }) {
    return SavingsAccount(
      id: id ?? this.id,
      accountName: accountName ?? this.accountName,
      bankId: bankId ?? this.bankId,
      accountNumber: accountNumber ?? this.accountNumber,
      accountType: accountType ?? this.accountType,
      openedOn: openedOn ?? this.openedOn,
      closedOn: closedOn ?? this.closedOn,
      status: status ?? this.status,
      interestRate: interestRate ?? this.interestRate,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
