import 'package:flutter_test/flutter_test.dart';
import 'package:almanac/finance/savings_calculator.dart';
import 'package:almanac/finance/savings_goal_types.dart';

SavingsGoal _goal({
  double targetAmount = 120000,
  double savedAmount = 0,
  DateTime? targetDate,
  DateTime? createdAt,
  double monthlyLivingExpenses = 0,
  SavingsPayRhythm payRhythm = SavingsPayRhythm.monthly,
  int payday1Day = 15,
  int payday2Day = 1,
  double advanceShare = 0.4,
  int cushionMonths = 0,
}) {
  return SavingsGoal(
    id: 'g1',
    profileId: 'default',
    title: 'Vacation',
    targetAmount: targetAmount,
    savedAmount: savedAmount,
    targetDate: targetDate ?? DateTime(2026, 12, 31),
    monthlyLivingExpenses: monthlyLivingExpenses,
    payRhythm: payRhythm,
    payday1Day: payday1Day,
    payday2Day: payday2Day,
    advanceShare: advanceShare,
    cushionMonths: cushionMonths,
    createdAt: createdAt ?? DateTime(2026, 6, 1),
  );
}

void main() {
  test('remaining amount subtracts what is already saved', () {
    final plan = computeSavingsPlan(
      goal: _goal(savedAmount: 20000, monthlyLivingExpenses: 30000),
      asOf: DateTime(2026, 6, 15),
      monthlyNetIncome: 85000,
    );

    expect(plan.remainingAmount, 100000);
    expect(plan.monthlySavingsNeeded, closeTo(100000 / 7, 0.01));
    expect(plan.totalMonthlyBudget, plan.monthlySavingsNeeded + 30000);
    expect(plan.surplusAfterBudget, isNotNull);
    expect(plan.daysRemaining, greaterThan(0));
    expect(plan.remainingPaydays, 7);
  });

  test('overdue goal requires remaining amount immediately', () {
    final monthly = computeMonthlySavingsNeeded(
      targetAmount: 50000,
      savedAmount: 10000,
      targetDate: DateTime(2026, 1, 1),
      asOf: DateTime(2026, 6, 1),
    );

    expect(monthly, 40000);
  });

  test('advance and salary split remaining across remaining paydays', () {
    final plan = computeSavingsPlan(
      goal: _goal(
        savedAmount: 20000,
        payRhythm: SavingsPayRhythm.advanceAndSalary,
        payday1Day: 15,
        payday2Day: 1,
        advanceShare: 0.4,
      ),
      asOf: DateTime(2026, 6, 15),
    );

    expect(plan.remainingPaydays, 13);
    expect(plan.advanceContribution, closeTo(6250, 0.01));
    expect(plan.salaryContribution, closeTo(9375, 0.01));
    expect(plan.monthlySavingsNeeded, closeTo(15625, 0.01));
    expect(
      plan.advanceContribution * 7 + plan.salaryContribution * 6,
      closeTo(plan.remainingAmount, 0.01),
    );
  });

  test('cushion is a floor on already saved, not extra monthly debt', () {
    final plan = computeSavingsPlan(
      goal: _goal(
        targetAmount: 80000,
        savedAmount: 20000,
        monthlyLivingExpenses: 40000,
        cushionMonths: 3,
        payRhythm: SavingsPayRhythm.advanceAndSalary,
      ),
      asOf: DateTime(2026, 6, 15),
    );

    expect(plan.cushionTarget, 120000);
    expect(plan.cushionGap, 100000);
    expect(plan.remainingAmount, 60000);
  });

  test('funded goal needs no further deposits', () {
    final plan = computeSavingsPlan(
      goal: _goal(targetAmount: 50000, savedAmount: 50000),
      asOf: DateTime(2026, 6, 15),
    );

    expect(plan.remainingAmount, 0);
    expect(plan.monthlySavingsNeeded, 0);
    expect(plan.advanceContribution, 0);
    expect(plan.salaryContribution, 0);
  });

  test('round-trips payday fields through json', () {
    final goal = _goal(
      payRhythm: SavingsPayRhythm.advanceAndSalary,
      payday1Day: 20,
      payday2Day: 5,
      advanceShare: 0.45,
      cushionMonths: 6,
      savedAmount: 1500,
    );

    final restored = SavingsGoal.fromJson(goal.toJson());
    expect(restored.payRhythm, SavingsPayRhythm.advanceAndSalary);
    expect(restored.payday1Day, 20);
    expect(restored.payday2Day, 5);
    expect(restored.advanceShare, closeTo(0.45, 0.0001));
    expect(restored.cushionMonths, 6);
    expect(restored.savedAmount, 1500);
  });
}
