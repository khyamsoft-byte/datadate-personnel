import 'package:datetime/core/widgets/animated_search_border.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('search border runs two cycles then stops and disappears', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AnimatedSearchBottomBorder(
            child: SizedBox(width: 300, height: 56),
          ),
        ),
      ),
    );
    final line = find.byKey(const ValueKey('animated-search-lime-line'));
    expect(line, findsOneWidget);
    // Two full cycles = 4 passes x 2.6s, then fade-out.
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(line, findsNothing);
    // No pending timers/animations left running forever.
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
