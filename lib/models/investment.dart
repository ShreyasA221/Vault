import '../app/services/date_time_service.dart';

/// What an investment is. Each kind uses a few fields of its own on top of
/// the shared ones; see [Investment].
enum InvestmentKind {
  ppf('PPF', 'PPF'),
  epf('EPF', 'EPF'),
  insurance('Insurance', 'Insurance'),
  metal('Metal', 'Gold & silver');

  final String databaseValue;
  final String label;

  const InvestmentKind(this.databaseValue, this.label);

  static InvestmentKind fromDatabase(String value) {
    return InvestmentKind.values.firstWhere(
      (kind) => kind.databaseValue == value,
      orElse: () => InvestmentKind.ppf,
    );
  }
}

enum InvestmentStatus {
  active('Active', 'Active'),
  closed('Closed', 'Closed');

  final String databaseValue;
  final String label;

  const InvestmentStatus(this.databaseValue, this.label);

  static InvestmentStatus fromDatabase(String value) {
    return InvestmentStatus.values.firstWhere(
      (status) => status.databaseValue == value,
      orElse: () => InvestmentStatus.active,
    );
  }
}

/// How often an insurance premium falls due.
enum PremiumFrequency {
  yearly('Yearly', 'Yearly', 12),
  halfYearly('Half-yearly', 'Half-yearly', 6),
  quarterly('Quarterly', 'Quarterly', 3),
  monthly('Monthly', 'Monthly', 1);

  final String databaseValue;
  final String label;
  final int months;

  const PremiumFrequency(this.databaseValue, this.label, this.months);

  static PremiumFrequency fromDatabase(String? value) {
    return PremiumFrequency.values.firstWhere(
      (f) => f.databaseValue == value,
      orElse: () => PremiumFrequency.yearly,
    );
  }

  static Map<PremiumFrequency, String> get options => {
        for (final f in PremiumFrequency.values) f: f.label,
      };
}

enum Metal {
  gold('Gold', 'Gold'),
  silver('Silver', 'Silver');

  final String databaseValue;
  final String label;

  const Metal(this.databaseValue, this.label);

  static Metal fromDatabase(String? value) {
    return Metal.values.firstWhere(
      (m) => m.databaseValue == value,
      orElse: () => Metal.gold,
    );
  }

  /// Purities offered for this metal, purest first. The rate entered in
  /// Vault is for the purest one; the rest are valued in proportion.
  List<Purity> get purities => [
        for (final p in Purity.values)
          if (p.metal == this) p,
      ];

  Map<Purity, String> get purityOptions => {
        for (final p in purities) p: p.label,
      };
}

enum Purity {
  k24('24K', '24K (999)', Metal.gold, 1.0),
  k22('22K', '22K (916)', Metal.gold, 22 / 24),
  k18('18K', '18K (750)', Metal.gold, 18 / 24),
  s999('999', '999 fine', Metal.silver, 1.0),
  s925('925', '925 sterling', Metal.silver, 0.925);

  final String databaseValue;
  final String label;
  final Metal metal;

  /// Share of the purest grade's rate this purity is worth.
  final double fraction;

  const Purity(this.databaseValue, this.label, this.metal, this.fraction);

  static Purity fromDatabase(String? value, Metal metal) {
    return Purity.values.firstWhere(
      (p) => p.databaseValue == value && p.metal == metal,
      orElse: () => metal.purities.first,
    );
  }
}

/// A PPF, an EPF, an insurance policy or a piece of gold or silver.
///
/// Amounts are in paise. Fields that do not apply to a kind are null.
class Investment {
  final int? id;
  final InvestmentKind kind;
  final String name;

  /// Bank or post office for PPF, employer for EPF, insurer (LIC, PLI) for
  /// insurance, jeweller for metal.
  final String? institution;
  final String? referenceNumber;

  /// Opening date, policy start, or purchase date for metal.
  final DateTime? startDate;

  /// When the money becomes free: PPF maturity, policy maturity. Null when
  /// it has none (EPF unlocks at retirement, metal is never locked).
  final DateTime? maturityDate;

  /// Last known balance, for PPF and EPF.
  final int? currentValue;
  final DateTime? valueAsOf;

  // Insurance
  final int? premiumAmount;
  final PremiumFrequency? premiumFrequency;
  final DateTime? nextPremiumDate;
  final int? sumAssured;
  final int? maturityAmount;

  // Metal
  final Metal? metal;
  final Purity? purity;
  final double? weightGrams;
  final int? purchaseAmount;

  final InvestmentStatus status;
  final String? notes;

  final String createdAt;
  final String updatedAt;

  const Investment({
    this.id,
    required this.kind,
    required this.name,
    this.institution,
    this.referenceNumber,
    this.startDate,
    this.maturityDate,
    this.currentValue,
    this.valueAsOf,
    this.premiumAmount,
    this.premiumFrequency,
    this.nextPremiumDate,
    this.sumAssured,
    this.maturityAmount,
    this.metal,
    this.purity,
    this.weightGrams,
    this.purchaseAmount,
    this.status = InvestmentStatus.active,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isActive => status == InvestmentStatus.active;

  factory Investment.fromMap(Map<String, dynamic> map) {
    final kind = InvestmentKind.fromDatabase(map['kind'] as String);
    final metal = kind == InvestmentKind.metal
        ? Metal.fromDatabase(map['metal'] as String?)
        : null;

    return Investment(
      id: map['id'] as int?,
      kind: kind,
      name: map['name'] as String,
      institution: map['institution'] as String?,
      referenceNumber: map['reference_number'] as String?,
      startDate: DateTimeService.parse(map['start_date'] as String?),
      maturityDate: DateTimeService.parse(map['maturity_date'] as String?),
      currentValue: map['current_value'] as int?,
      valueAsOf: DateTimeService.parse(map['value_as_of'] as String?),
      premiumAmount: map['premium_amount'] as int?,
      premiumFrequency: kind == InvestmentKind.insurance
          ? PremiumFrequency.fromDatabase(map['premium_frequency'] as String?)
          : null,
      nextPremiumDate:
          DateTimeService.parse(map['next_premium_date'] as String?),
      sumAssured: map['sum_assured'] as int?,
      maturityAmount: map['maturity_amount'] as int?,
      metal: metal,
      purity: metal == null
          ? null
          : Purity.fromDatabase(map['purity'] as String?, metal),
      weightGrams: (map['weight_grams'] as num?)?.toDouble(),
      purchaseAmount: map['purchase_amount'] as int?,
      status: InvestmentStatus.fromDatabase(map['status'] as String),
      notes: map['notes'] as String?,
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'kind': kind.databaseValue,
      'name': name,
      'institution': institution,
      'reference_number': referenceNumber,
      'start_date': DateTimeService.storeNullable(startDate),
      'maturity_date': DateTimeService.storeNullable(maturityDate),
      'current_value': currentValue,
      'value_as_of': DateTimeService.storeNullable(valueAsOf),
      'premium_amount': premiumAmount,
      'premium_frequency': premiumFrequency?.databaseValue,
      'next_premium_date': DateTimeService.storeNullable(nextPremiumDate),
      'sum_assured': sumAssured,
      'maturity_amount': maturityAmount,
      'metal': metal?.databaseValue,
      'purity': purity?.databaseValue,
      'weight_grams': weightGrams,
      'purchase_amount': purchaseAmount,
      'status': status.databaseValue,
      'notes': notes,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}

/// Today's rate per gram of the purest grade of each metal, in paise.
class MetalRates {
  final int? goldPerGram;
  final int? silverPerGram;
  final DateTime? updatedOn;

  const MetalRates({this.goldPerGram, this.silverPerGram, this.updatedOn});

  int? rateFor(Metal metal) => switch (metal) {
        Metal.gold => goldPerGram,
        Metal.silver => silverPerGram,
      };
}
