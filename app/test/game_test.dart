import 'package:flutter_test/flutter_test.dart';
import 'package:memory_lock/box_service.dart';
import 'package:memory_lock/models.dart';

void main() {
  test('leaderboard sorts by time and filters today', () {
    final now = DateTime(2026, 12, 2, 15);
    final today = DateTime(2026, 12, 2, 9).millisecondsSinceEpoch;
    final old = DateTime(2026, 12, 1, 23).millisecondsSinceEpoch;
    final all = [
      Score('B', 150, 1, today),
      Score('Old', 90, 2, old),
      Score('A', 150, 2, today),
    ];
    expect(topScores(all, now: now).map((s) => s.player), ['Old', 'A', 'B']);
    expect(
        topScores(all, today: true, now: now).map((s) => s.player), ['A', 'B']);
  });

  test('bad combo from the database falls back to the default', () {
    expect(BoxSettings.fromMap({'combo': '9999'}).combo, '2031');
    expect(BoxSettings.fromMap({'combo': '0123'}).combo, '0123');
  });

  test('press count is read from the box status', () {
    expect(BoxStatus.fromMap({'state': 'binary', 'count': 5}).count, 5);
    expect(BoxStatus.fromMap({}).count, 0);
  });

  test('player keys avoid characters Firebase rejects', () {
    expect(playerKey(' J.R/#1 '), 'j_r__1');
  });

  testWidgets('demo box: start, hint penalty, win and score', (tester) async {
    final box = DemoBoxService();
    await box.send('start', player: 'Zed');
    expect(box.status.state, 'simon');
    await box.send('hint');
    expect(box.status.timeLeft, 160);
    await tester.pump(const Duration(seconds: 40));
    expect(box.status.state, 'won');
    expect(box.scores.last.player, 'Zed');
    expect(box.scores.last.seconds, 56);
    box.dispose();
  });
}
