
class Bank {
  final int? id;
  final String bankName;
  final String shortName;
  final String branchName;
  /// Optional. Stored upper case, or null when not entered.
  final String? ifscCode;
  final String? notes;
  final String createdAt;
  final String updatedAt;

  const Bank({
    this.id,
    required this.bankName,
    required this.shortName,
    required this.branchName,
    this.ifscCode,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  /// `SBI - Andheri West`, or just `SBI` when no branch was entered. Used
  /// wherever a bank is picked from a list.
  String get displayName =>
      branchName.trim().isEmpty ? shortName : '$shortName - $branchName';

  factory Bank.fromMap(Map<String, dynamic> map) {
    return Bank(
      id: map['id'] as int?,
      bankName: map['bank_name'] as String,
      shortName: map['short_name'] as String,
      branchName: map['branch_name'] as String,
      ifscCode: map['ifsc_code'] as String?,
      notes: map['notes'] as String?,
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'bank_name': bankName,
      'short_name': shortName,
      'branch_name': branchName,
      'ifsc_code': (ifscCode == null || ifscCode!.trim().isEmpty)
          ? null
          : ifscCode!.trim().toUpperCase(),
      'notes': notes,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }

  Bank copyWith({
    int? id,
    String? bankName,
    String? shortName,
    String? branchName,
    String? ifscCode,
    String? notes,
    String? createdAt,
    String? updatedAt,
  }) {
    return Bank(
      id: id ?? this.id,
      bankName: bankName ?? this.bankName,
      shortName: shortName ?? this.shortName,
      branchName: branchName ?? this.branchName,
      ifscCode: ifscCode ?? this.ifscCode,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
