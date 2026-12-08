import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:memory_lock/box_service.dart';
import 'package:memory_lock/main.dart';

void main() {
  testWidgets('How to Play opens from the title screen and closes', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    tester.view.physicalSize = const Size(420, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final box = DemoBoxService();
    await tester.pumpWidget(MemoryLockApp(box));
    await tester.tap(find.text('HOW TO PLAY'));
    await tester.pumpAndSettle();
    expect(find.text('STAGE 2: BINARY CODE'), findsOneWidget);
    await tester.tap(find.text('GOT IT'));
    await tester.pumpAndSettle();
    expect(find.text('START'), findsOneWidget);
    box.dispose();
  });

  testWidgets('a round opens the live screen, then the result', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final box = DemoBoxService();
    await tester.pumpWidget(MemoryLockApp(box));

    await tester.tap(find.text('Ana'));
    await tester.pump();
    await tester.tap(find.text('START'));
    await tester.pump();
    expect(find.text('GET READY'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('LIVE GAME'), findsOneWidget);
    expect(find.text('HINT SHOP'), findsOneWidget);

    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('UNLOCKED!'), findsOneWidget);

    await tester.ensureVisible(find.text('PLAY AGAIN'));
    await tester.tap(find.text('PLAY AGAIN'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('LEADERBOARD'), findsOneWidget);

    // A second round must open the live screen again.
    await tester.tap(find.text('START'));
    await tester.pump();
    expect(find.text('GET READY'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('LIVE GAME'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    box.dispose();
  });
}
