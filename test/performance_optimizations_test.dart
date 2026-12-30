import 'dart:async';

import 'package:datetime/core/motion/app_motion.dart';
import 'package:datetime/core/providers/async_load_guard.dart';
import 'package:datetime/core/utils/jalali.dart';
import 'package:datetime/features/business/agenda_index.dart';
import 'package:datetime/features/business/business_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AsyncLoadGuard', () {
    test('درخواست هم‌کلید هم‌زمان فقط یک بار اجرا می‌شود', () async {
      final guard = AsyncLoadGuard();
      var runs = 0;
      final gate = Completer<void>();
      Future<void> task(int generation) async {
        runs++;
        await gate.future;
      }

      final first = guard.run('same', task);
      final second = guard.run('same', task);
      expect(runs, 1);
      gate.complete();
      await Future.wait([first, second]);
      expect(runs, 1);
    });

    test('پاسخ نسل قدیمی بعد از درخواست تازه معتبر نیست', () async {
      final guard = AsyncLoadGuard();
      final gate = Completer<void>();
      int? oldGeneration;
      int? newGeneration;
      final old = guard.run('old', (generation) async {
        oldGeneration = generation;
        await gate.future;
      });
      final fresh = guard.run('new', (generation) async {
        newGeneration = generation;
      });
      await fresh;
      expect(guard.isCurrent(oldGeneration!), isFalse);
      expect(guard.isCurrent(newGeneration!), isTrue);
      gate.complete();
      await old;
    });

    test('invalidate و force درخواست تازه را اجرا می‌کنند', () async {
      final guard = AsyncLoadGuard();
      var runs = 0;
      final gate = Completer<void>();
      final first = guard.run('same', (generation) async {
        runs++;
        await gate.future;
      });
      guard.invalidate();
      final second = guard.run('same', (generation) async {
        runs++;
      });
      await second;
      expect(runs, 2);
      gate.complete();
      await first;

      final thirdGate = Completer<void>();
      final third = guard.run('same', (generation) async {
        runs++;
        await thirdGate.future;
      });
      final forced = guard.run('same', (generation) async {
        runs++;
      }, force: true);
      await forced;
      expect(runs, 4);
      thirdGate.complete();
      await third;
    });
  });

  group('AgendaIndex', () {
    test('روزها، ترتیب و خلاصه دقیق حفظ می‌شوند', () {
      final today = JalaliDate(1405, 1, 10);
      final todayDate = today.toDateTime();
      final yesterday = today.addDays(-1).toDateTime();
      final index = AgendaIndex.build(
        followUps: [
          CustomerFollowUp(
            id: 'late',
            customerName: 'ب',
            scheduledAt: todayDate.add(const Duration(hours: 12)),
          ),
          CustomerFollowUp(
            id: 'early',
            customerName: 'الف',
            scheduledAt: todayDate.add(const Duration(hours: 9)),
            status: FollowUpStatus.successful,
          ),
          CustomerFollowUp(
            id: 'other',
            customerName: 'ج',
            scheduledAt: yesterday,
          ),
        ],
        invoicesWithDueBalance: [
          Invoice(
            id: 'inv-old',
            number: '1',
            customerName: 'الف',
            customerId: 'c1',
            dueAt: yesterday,
          ),
          Invoice(
            id: 'inv-today',
            number: '2',
            customerName: 'ب',
            customerId: 'c2',
            dueAt: todayDate,
          ),
        ],
        checks: [
          BizCheck(
            id: 'check-today',
            direction: CheckDirection.received,
            amount: 100,
            dueAt: todayDate,
          ),
          BizCheck(
            id: 'check-done',
            direction: CheckDirection.received,
            amount: 100,
            dueAt: todayDate,
            status: CheckStatus.collected,
          ),
        ],
      );

      final agenda = index.agendaFor(today);
      expect(agenda.followUps.map((f) => f.id), ['early', 'late']);
      expect(agenda.invoices.map((i) => i.id), ['inv-today']);
      expect(agenda.checks.map((c) => c.id), ['check-today']);
      expect(index.agendaFor(today.addDays(1)).isEmpty, isTrue);

      final summary = index.summary(
        visibleMonth: JalaliDate(1405, 1, 1),
        today: today,
      );
      expect(summary.monthFollowUps, 3);
      expect(summary.monthInvoiceDues, 2);
      expect(summary.todayFollowUps, 2);
      expect(summary.overdueInvoices, 1);
      expect(summary.successfulThisMonth, 1);
    });
  });

  group('CounterUp', () {
    setUp(CounterUp.resetOnceCacheForTest);

    Widget app(double value) => MaterialApp(
      home: Scaffold(
        body: CounterUp(
          onceKey: 'test-counter',
          value: value,
          format: (v) => v.round().toString(),
        ),
      ),
    );

    testWidgets('بعد از یک بار اجرا، ساخت دوباره از صفر نمی‌شمارد', (
      tester,
    ) async {
      await tester.pumpWidget(app(100));
      await tester.pump(const Duration(milliseconds: 950));
      expect(find.text('100'), findsOneWidget);

      // شبیه برگشت به تب: ویجت کاملاً دوباره ساخته می‌شود.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(app(100));
      await tester.pump();
      expect(find.text('100'), findsOneWidget);
    });

    testWidgets('تغییر واقعی مقدار از مقدار قبلی حرکت می‌کند', (tester) async {
      await tester.pumpWidget(app(100));
      await tester.pump(const Duration(milliseconds: 950));
      await tester.pumpWidget(app(200));
      await tester.pump(const Duration(milliseconds: 100));
      final text = tester.widget<Text>(find.byType(Text)).data!;
      expect(int.parse(text), greaterThan(100));
      await tester.pump(const Duration(milliseconds: 950));
      expect(find.text('200'), findsOneWidget);
    });
  });
}
