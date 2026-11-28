import 'savings_goal_calendar_projection.dart';

/// Как приходят деньги: один раз в месяц или аванс + зарплата.
enum SavingsPayRhythm { monthly, advanceAndSalary }

const defaultSavingsPayday1Day = 15;
const defaultSavingsPayday2Day = 1;
const defaultSavingsAdvanceShare = 0.4;

SavingsPayRhythm savingsPayRhythmFromJson(Object? raw) {
  if (raw == 'advanceAndSalary') return SavingsPayRhythm.advanceAndSalary;
  return SavingsPayRhythm.monthly;
}

String savingsPayRhythmToJson(SavingsPayRhythm rhythm) {
  return switch (rhythm) {
    SavingsPayRhythm.monthly => 'monthly',
    SavingsPayRhythm.advanceAndSalary => 'advanceAndSalary',
  };
}

int clampSavingsPaydayDay(int day) => day.clamp(1, 28);

double clampSavingsAdvanceShare(double share) => share.clamp(0.05, 0.95);

int clampSavingsCushionMonths(int months) {
  if (months >= 6) return 6;
  if (months >= 3) return 3;
  return 0;
}

/// Цель накопления: сумма, срок, ритм выплат и обязательные траты.
class SavingsGoal {
  const SavingsGoal({
    required this.id,
    required this.profileId,
    required this.title,
    required this.targetAmount,
    required this.targetDate,
    this.note,
    this.monthlyLivingExpenses = 0,
    this.savedAmount = 0,
    this.colorValue,
    this.payRhythm = SavingsPayRhythm.monthly,
    this.payday1Day = defaultSavingsPayday1Day,
    this.payday2Day = defaultSavingsPayday2Day,
    this.advanceShare = defaultSavingsAdvanceShare,
    this.cushionMonths = 0,
    required this.createdAt,
  });

  final String id;
  final String profileId;
  final String title;
  final double targetAmount;
  final DateTime targetDate;
  final String? note;
  final double monthlyLivingExpenses;
  final double savedAmount;
  final int? colorValue;
  final SavingsPayRhythm payRhythm;
  final int payday1Day;
  final int payday2Day;
  final double advanceShare;
  final int cushionMonths;
  final DateTime createdAt;

  int get effectiveColorValue => colorValue ?? defaultSavingsGoalColorValue;

  bool get splitsAdvanceAndSalary =>
      payRhythm == SavingsPayRhythm.advanceAndSalary &&
      clampSavingsPaydayDay(payday1Day) != clampSavingsPaydayDay(payday2Day);

  SavingsGoal copyWith({
    String? id,
    String? profileId,
    String? title,
    double? targetAmount,
    DateTime? targetDate,
    String? note,
    double? monthlyLivingExpenses,
    double? savedAmount,
    int? colorValue,
    SavingsPayRhythm? payRhythm,
    int? payday1Day,
    int? payday2Day,
    double? advanceShare,
    int? cushionMonths,
    DateTime? createdAt,
  }) {
    return SavingsGoal(
      id: id ?? this.id,
      profileId: profileId ?? this.profileId,
      title: title ?? this.title,
      targetAmount: targetAmount ?? this.targetAmount,
      targetDate: targetDate ?? this.targetDate,
      note: note ?? this.note,
      monthlyLivingExpenses:
          monthlyLivingExpenses ?? this.monthlyLivingExpenses,
      savedAmount: savedAmount ?? this.savedAmount,
      colorValue: colorValue ?? this.colorValue,
      payRhythm: payRhythm ?? this.payRhythm,
      payday1Day: payday1Day ?? this.payday1Day,
      payday2Day: payday2Day ?? this.payday2Day,
      advanceShare: advanceShare ?? this.advanceShare,
      cushionMonths: cushionMonths ?? this.cushionMonths,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'profileId': profileId,
      'title': title,
      'targetAmount': targetAmount,
      'targetDate': DateTime(
        targetDate.year,
        targetDate.month,
        targetDate.day,
      ).toIso8601String(),
      if (note != null && note!.isNotEmpty) 'note': note,
      if (monthlyLivingExpenses > 0)
        'monthlyLivingExpenses': monthlyLivingExpenses,
      if (savedAmount > 0) 'savedAmount': savedAmount,
      if (effectiveColorValue != defaultSavingsGoalColorValue)
        'colorValue': effectiveColorValue,
      if (payRhythm != SavingsPayRhythm.monthly)
        'payRhythm': savingsPayRhythmToJson(payRhythm),
      if (clampSavingsPaydayDay(payday1Day) != defaultSavingsPayday1Day)
        'payday1Day': clampSavingsPaydayDay(payday1Day),
      if (clampSavingsPaydayDay(payday2Day) != defaultSavingsPayday2Day)
        'payday2Day': clampSavingsPaydayDay(payday2Day),
      if ((advanceShare - defaultSavingsAdvanceShare).abs() > 0.0001)
        'advanceShare': clampSavingsAdvanceShare(advanceShare),
      if (clampSavingsCushionMonths(cushionMonths) > 0)
        'cushionMonths': clampSavingsCushionMonths(cushionMonths),
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory SavingsGoal.fromJson(Map<String, dynamic> json) {
    return SavingsGoal(
      id: json['id'] as String,
      profileId: json['profileId'] as String,
      title: json['title'] as String,
      targetAmount: (json['targetAmount'] as num).toDouble(),
      targetDate: DateTime.parse(json['targetDate'] as String),
      note: json['note'] as String?,
      monthlyLivingExpenses:
          (json['monthlyLivingExpenses'] as num?)?.toDouble() ?? 0,
      savedAmount: (json['savedAmount'] as num?)?.toDouble() ?? 0,
      colorValue:
          (json['colorValue'] as num?)?.toInt() ?? defaultSavingsGoalColorValue,
      payRhythm: savingsPayRhythmFromJson(json['payRhythm']),
      payday1Day: clampSavingsPaydayDay(
        (json['payday1Day'] as num?)?.toInt() ?? defaultSavingsPayday1Day,
      ),
      payday2Day: clampSavingsPaydayDay(
        (json['payday2Day'] as num?)?.toInt() ?? defaultSavingsPayday2Day,
      ),
      advanceShare: clampSavingsAdvanceShare(
        (json['advanceShare'] as num?)?.toDouble() ??
            defaultSavingsAdvanceShare,
      ),
      cushionMonths: clampSavingsCushionMonths(
        (json['cushionMonths'] as num?)?.toInt() ?? 0,
      ),
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}

/// Расчёт по цели накопления.
class SavingsPlanSummary {
  const SavingsPlanSummary({
    required this.goal,
    required this.daysRemaining,
    required this.monthsRemaining,
    required this.remainingAmount,
    required this.remainingPaydays,
    required this.monthlySavingsNeeded,
    required this.advanceContribution,
    required this.salaryContribution,
    required this.monthlyLivingExpenses,
    required this.totalMonthlyBudget,
    required this.cushionTarget,
    required this.cushionGap,
    required this.isOverdue,
    this.surplusAfterBudget,
  });

  final SavingsGoal goal;
  final int daysRemaining;
  final int monthsRemaining;
  final double remainingAmount;
  final int remainingPaydays;
  final double monthlySavingsNeeded;
  final double advanceContribution;
  final double salaryContribution;
  final double monthlyLivingExpenses;
  final double totalMonthlyBudget;
  final double cushionTarget;
  final double cushionGap;
  final bool isOverdue;

  /// Остаток после отложений и обязательных трат (если передан заработок).
  final double? surplusAfterBudget;
}
