import 'package:flutter_test/flutter_test.dart';
import 'package:match_word/features/game/computer_play.dart';

void main() {
  group('ComputerPlay', () {
    test('the same turn always waits the same length', () {
      expect(
        ComputerPlay.pauseFor(
          wordIndex: 4,
          exchangeCount: 2,
          guessing: true,
          afterWrong: false,
        ),
        ComputerPlay.pauseFor(
          wordIndex: 4,
          exchangeCount: 2,
          guessing: true,
          afterWrong: false,
        ),
      );
    });

    test('a miss on the board adds a little reading time', () {
      final calm = ComputerPlay.pauseFor(
        wordIndex: 1,
        exchangeCount: 0,
        guessing: true,
        afterWrong: false,
      );
      final after = ComputerPlay.pauseFor(
        wordIndex: 1,
        exchangeCount: 0,
        guessing: true,
        afterWrong: true,
      );
      expect(after - calm, const Duration(seconds: 2));
    });

    test('some turns are slower, and not every turn', () {
      final waits = <int>{};
      for (var word = 0; word < 40; word++) {
        for (var exchange = 0; exchange < 4; exchange++) {
          for (final guessing in const [false, true]) {
            waits.add(
              ComputerPlay.pauseFor(
                wordIndex: word,
                exchangeCount: exchange,
                guessing: guessing,
                afterWrong: false,
              ).inMilliseconds,
            );
          }
        }
      }
      expect(waits.length, greaterThan(1));
    });
  });
}
