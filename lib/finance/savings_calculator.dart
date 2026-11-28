import 'dart:math' as math;
import '../calendar/calendar_event_index.dart';
import 'savings_goal_types.dart';

/// Накопления: платить себе с каждой выплаты, сначала подушка, цель — с остатка.
///
/// 1. Считаем долг цели: `max(0, сумма − уже накоплено)`.
/// 2. Раскладываем долг по оставшимся выплатам до срока — не по календарным
///    месяцам. Аванс и зарплата — две выплаты с весом доли дохода.
/// 3. Подушка (3 или 6 мес. обязательных трат) не увеличивает взнос сама:
///    это пол, который стоит закрыть из уже накопленного раньше цели.
/// 4. Обязательные траты вычитаются из заработка; копить можно только с
///    остатка («плати себе первым» с каждой выплаты).

DateTime _dateOnly(DateTime value) => calendarDayKey(value);

enum SavingsPaydayKind { monthly, advance, salary }

class SavingsPaydaySlot {
  const SavingsPaydaySlot({
    required this.date,
    required this.kind,
    required this.weight,
  });

  final DateTime date;
  final SavingsPaydayKind kind;
  final double weight;
}

double remainingSavingsAmount(SavingsGoal goal) {
  final remaining = goal.targetAmount - goal.savedAmount;
  return remaining > 0 ? remaining : 0;
}

double savingsCushionTarget(SavingsGoal goal) {
  final months = clampSavingsCushionMonths(goal.cushionMonths);
  if (months <= 0 || goal.monthlyLivingExpenses <= 0) return 0;
  return goal.monthlyLivingExpenses * months;
}

int savingsDaysRemaining({required DateTime targetDate, DateTime? asOf}) {
  final today = _dateOnly(asOf ?? DateTime.now());
  final deadline = _dateOnly(targetDate);
  return deadline.difference(today).inDays;
}

int savingsMonthsRemaining({required DateTime targetDate, DateTime? asOf}) {
  final days = savingsDaysRemaining(targetDate: targetDate, asOf: asOf);
  if (days <= 0) return 0;
  return math.max(1, (days / 30.4375).ceil());
}

List<SavingsPaydaySlot> savingsPaydaysUntil({
  required SavingsGoal goal,
  DateTime? asOf,
}) {
  final start = _dateOnly(asOf ?? DateTime.now());
  final end = _dateOnly(goal.targetDate);
  if (end.isBefore(start)) return const [];

  final day1 = clampSavingsPaydayDay(goal.payday1Day);
  final day2 = clampSavingsPaydayDay(goal.payday2Day);
  final share = clampSavingsAdvanceShare(goal.advanceShare);
  final twice = goal.splitsAdvanceAndSalary;

  final slots = <SavingsPaydaySlot>[];
  var cursor = DateTime(start.year, start.month, 1);
  final last = DateTime(end.year, end.month, 1);
  while (!cursor.isAfter(last)) {
    void addSlot(int day, SavingsPaydayKind kind, double weight) {
      final date = DateTime(cursor.year, cursor.month, day);
      if (date.isBefore(start) || date.isAfter(end)) return;
      slots.add(SavingsPaydaySlot(date: date, kind: kind, weight: weight));
    }

    if (twice) {
      addSlot(day1, SavingsPaydayKind.advance, share);
      addSlot(day2, SavingsPaydayKind.salary, 1 - share);
    } else {
      addSlot(day1, SavingsPaydayKind.monthly, 1);
    }
    cursor = DateTime(cursor.year, cursor.month + 1, 1);
  }
  slots.sort((a, b) => a.date.compareTo(b.date));
  return slots;
}

double computeMonthlySavingsNeeded({
  required double targetAmount,
  required DateTime targetDate,
  DateTime? asOf,
  double savedAmount = 0,
}) {
  return computeSavingsPlan(
    goal: SavingsGoal(
      id: 'preview',
      profileId: 'preview',
      title: '',
      targetAmount: targetAmount,
      targetDate: targetDate,
      savedAmount: savedAmount,
      createdAt: asOf ?? DateTime.now(),
    ),
    asOf: asOf,
  ).monthlySavingsNeeded;
}

SavingsPlanSummary computeSavingsPlan({
  required SavingsGoal goal,
  DateTime? asOf,
  double? monthlyNetIncome,
}) {
  final days = savingsDaysRemaining(targetDate: goal.targetDate, asOf: asOf);
  final remaining = remainingSavingsAmount(goal);
  final slots = savingsPaydaysUntil(goal: goal, asOf: asOf);
  final totalWeight = slots.fold<double>(0, (sum, slot) => sum + slot.weight);
  final living = goal.monthlyLivingExpenses;
  final cushionTarget = savingsCushionTarget(goal);
  final cushionGap = math.max(0.0, cushionTarget - goal.savedAmount);
  final isOverdue = days < 0;

  var advanceContribution = 0.0;
  var salaryContribution = 0.0;
  var monthlySavings = remaining;

  if (remaining <= 0) {
    monthlySavings = 0;
  } else if (slots.isNotEmpty && totalWeight > 0) {
    double amountFor(SavingsPaydayKind kind) {
      for (final slot in slots) {
        if (slot.kind == kind) {
          return remaining * slot.weight / totalWeight;
        }
      }
      return 0;
    }

    advanceContribution = amountFor(SavingsPaydayKind.advance);
    salaryContribution = amountFor(SavingsPaydayKind.salary);
    monthlySavings = remaining * math.min(1.0, 1.0 / totalWeight);
    if (!goal.splitsAdvanceAndSalary) {
      monthlySavings = amountFor(SavingsPaydayKind.monthly);
    }
  }

  final monthKeys = <String>{
    for (final slot in slots) '${slot.date.year}-${slot.date.month}',
  };
  final months = monthKeys.isEmpty
      ? (days > 0
            ? savingsMonthsRemaining(targetDate: goal.targetDate, asOf: asOf)
            : 0)
      : monthKeys.length;

  final budget = monthlySavings + living;
  double? surplus;
  if (monthlyNetIncome != null && monthlyNetIncome > 0) {
    surplus = monthlyNetIncome - budget;
  }

  return SavingsPlanSummary(
    goal: goal,
    daysRemaining: days,
    monthsRemaining: months,
    remainingAmount: remaining,
    remainingPaydays: slots.length,
    monthlySavingsNeeded: monthlySavings,
    advanceContribution: advanceContribution,
    salaryContribution: salaryContribution,
    monthlyLivingExpenses: living,
    totalMonthlyBudget: budget,
    cushionTarget: cushionTarget,
    cushionGap: cushionGap,
    isOverdue: isOverdue,
    surplusAfterBudget: surplus,
  );
}

List<SavingsPlanSummary> computeSavingsPlans({
  required Iterable<SavingsGoal> goals,
  DateTime? asOf,
  double? monthlyNetIncome,
}) {
  return goals
      .map(
        (goal) => computeSavingsPlan(
          goal: goal,
          asOf: asOf,
          monthlyNetIncome: monthlyNetIncome,
        ),
      )
      .toList(growable: false);
}
