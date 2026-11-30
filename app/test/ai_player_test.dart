import 'package:flutter_test/flutter_test.dart';
import 'package:match_word/features/game/ai_player.dart';
import 'package:match_word/features/game/clue_bank.dart';
import 'package:match_word/features/game/word_bank.dart';

void main() {
  group('AiPlayer.clueFor', () {
    test('never returns the secret word itself', () {
      for (final word in ['pancake', 'garden', 'RAINBOW', 'Puppy']) {
        for (var v = 0; v < 5; v++) {
          final clue = AiPlayer.clueFor(word, variant: v);
          expect(clue.toLowerCase(), isNot(equals(word.toLowerCase())));
          expect(clue.trim(), isNotEmpty);
        }
      }
    });

    test('offers different clues across variants for a bank word', () {
      final clues = {
        for (var v = 0; v < 3; v++) AiPlayer.clueFor('garden', variant: v),
      };
      expect(clues.length, greaterThan(1));
    });

    test('is deterministic for the same word + variant', () {
      expect(
        AiPlayer.clueFor('coffee', variant: 2),
        equals(AiPlayer.clueFor('coffee', variant: 2)),
      );
    });

    test('falls back gracefully for an unknown word', () {
      final clue = AiPlayer.clueFor('zzxq');
      expect(clue.trim(), isNotEmpty);
      expect(clue.toLowerCase(), isNot(equals('zzxq')));
    });

    // Ronna (Aug 2026): a stand-in echoed the clue the other team just gave.
    test('never repeats a clue already spent on the word', () {
      for (final word in ['garden', 'coffee', 'teapot', 'zzxq']) {
        final used = <String>[];
        // A word can need one clue per exchange before it is revealed.
        for (var i = 0; i < 5; i++) {
          final clue = AiPlayer.clueFor(word, variant: i, avoid: used);
          expect(
            used.map((u) => u.toLowerCase()),
            isNot(contains(clue.toLowerCase())),
            reason: 'repeat on $word after $used',
          );
          expect(clue.trim(), isNotEmpty);
          used.add(clue);
        }
      }
    });

    test('avoid is case-insensitive', () {
      final first = AiPlayer.clueFor('garden');
      final next = AiPlayer.clueFor('garden', avoid: [first.toUpperCase()]);
      expect(next.toLowerCase(), isNot(first.toLowerCase()));
    });

    test('never uses part of the secret word in the clue', () {
      for (final word in [
        'butterfly',
        'teapot',
        'rainbow',
        'snowman',
        'football',
        'sun',
        'tea',
      ]) {
        for (var v = 0; v < 8; v++) {
          final clue = AiPlayer.clueFor(word, variant: v).toLowerCase();
          final secret = word.toLowerCase();
          expect(clue, isNot(equals(secret)), reason: '$word → $clue');
          if (secret.length >= 3) {
            expect(clue.contains(secret), isFalse, reason: '$word in $clue');
          }
          if (clue.length >= 3) {
            expect(secret.contains(clue), isFalse, reason: '$clue in $word');
          }
        }
      }
    });

    test('never clues with Pass / Time (those skip the turn)', () {
      for (final word in WordBank.words.take(80).followedBy(const [
        'Pink',
        'approve',
        'zzxqabc',
      ])) {
        for (var v = 0; v < 5; v++) {
          final clue = AiPlayer.clueFor(word, variant: v).toLowerCase();
          expect(clue, isNot(equals('pass')), reason: '$word → $clue');
          expect(clue, isNot(equals('time')), reason: '$word → $clue');
        }
      }
    });

    test('never uses Starts*/Ends*/LetterCount clues', () {
      for (final word in WordBank.words.take(80).followedBy(const [
        'Pink',
        'Pillow',
        'Accelerate',
        'Zebra',
        'zzxqabc',
      ])) {
        for (var v = 0; v < 5; v++) {
          final clue = AiPlayer.clueFor(word, variant: v).toLowerCase();
          expect(clue.startsWith('starts'), isFalse, reason: '$word → $clue');
          expect(clue.startsWith('ends'), isFalse, reason: '$word → $clue');
          expect(clue.contains('letter'), isFalse, reason: '$word → $clue');
        }
      }
    });

    test('pink gets a color-style clue, not StartsP', () {
      final clue = AiPlayer.clueFor('pink');
      expect(clue.toLowerCase(), isNot(equals('startsp')));
      expect(
        ['color', 'blush', 'rose'].contains(clue.toLowerCase()),
        isTrue,
      );
    });
  });

  group('AiPlayer.guessFor', () {
    test('is deterministic for the same word + seed', () {
      expect(
        AiPlayer.guessFor('pancake', seed: 7),
        equals(AiPlayer.guessFor('pancake', seed: 7)),
      );
    });

    test('a wrong guess is never the secret word', () {
      // Sweep many seeds; every miss must be a different, real word.
      for (var seed = 0; seed < 200; seed++) {
        final guess = AiPlayer.guessFor('apple', seed: seed);
        if (guess.toLowerCase() != 'apple') {
          expect(guess.trim(), isNotEmpty);
          expect(guess.toLowerCase(), isNot(equals('apple')));
        }
      }
    });

    // A miss is a nearby word for the secret, not a distant member of the
    // same broad category. Saying the clue on the board back is a foul.
    test('a wrong guess is a near miss for that word', () {
      var misses = 0;
      for (var seed = 0; seed < 80; seed++) {
        final guess =
            AiPlayer.guessFor('garden', seed: seed, clue: 'Weeding').toLowerCase();
        if (guess == 'garden') continue;
        misses++;
        expect(guess, isNot('weeding'));
        expect(
          AiPlayer.nearMisses('garden', clue: 'Weeding')
              .map((w) => w.toLowerCase()),
          contains(guess),
          reason: 'unrelated miss "$guess"',
        );
      }
      expect(misses, greaterThan(0), reason: 'expected some misses to check');
    });

    // Ronna (Sep 2026): "the clue might be pipe and they will say cake".
    // A miss picked from the secret's family alone never had to have anything
    // to do with the clue on the board — and had nothing to do with it at all
    // whenever the secret the seat held had drifted from the word in play.
    test('a wrong guess answers the clue that was given', () {
      // "Pipes" is the bank's clue for Plumber, a word in the jobs family.
      final jobs = {
        for (final w in ClueBank.familyForClue('Pipes')) w.toLowerCase(),
      };
      expect(jobs, contains('plumber'));
      var misses = 0;
      for (var seed = 0; seed < 200; seed++) {
        // The secret is deliberately from a *different* family, standing in
        // for a seat whose cached word has drifted.
        final guess =
            AiPlayer.guessFor('cake', seed: seed, clue: 'Pipes').toLowerCase();
        if (guess == 'cake') continue;
        misses++;
        expect(jobs, contains(guess), reason: 'off-clue miss "$guess"');
      }
      expect(misses, greaterThan(0), reason: 'expected some misses to check');
    });

    test('a wrong guess never echoes the clue back (a foul)', () {
      for (var seed = 0; seed < 200; seed++) {
        final guess =
            AiPlayer.guessFor('eagle', seed: seed, clue: 'Talons');
        expect(guess.toLowerCase(), isNot('talons'));
      }
    });

    test('an unknown clue still stays near the secret', () {
      for (var seed = 0; seed < 40; seed++) {
        final guess =
            AiPlayer.guessFor('garden', seed: seed, clue: 'qqzzxw').toLowerCase();
        if (guess == 'garden') continue;
        expect(
          AiPlayer.nearMisses('garden', clue: 'qqzzxw')
              .map((w) => w.toLowerCase()),
          contains(guess),
        );
      }
    });

    test('lamb is answered with a near sheep word, not another animal', () {
      final allowed = {
        for (final w in AiPlayer.nearMisses('sheep', clue: 'lamb'))
          w.toLowerCase(),
      };
      expect(allowed, contains('wool'));
      expect(allowed, contains('ewe'));
      expect(allowed, isNot(contains('horse')));
      var misses = 0;
      for (var seed = 0; seed < 40; seed++) {
        final guess =
            AiPlayer.guessFor('sheep', seed: seed, clue: 'lamb').toLowerCase();
        if (guess == 'sheep') continue;
        misses++;
        expect(guess, isNot('horse'));
        expect(guess, isNot('lamb'));
        expect(allowed, contains(guess));
      }
      expect(misses, greaterThan(0));
    });

    test('reflection is answered with a near mirror word, not spoon', () {
      final allowed = {
        for (final w in AiPlayer.nearMisses('mirror', clue: 'reflection'))
          w.toLowerCase(),
      };
      expect(allowed, contains('glass'));
      expect(allowed, isNot(contains('spoon')));
      var misses = 0;
      for (var seed = 0; seed < 40; seed++) {
        final guess = AiPlayer.guessFor(
          'mirror',
          seed: seed,
          clue: 'reflection',
        ).toLowerCase();
        if (guess == 'mirror') continue;
        misses++;
        expect(guess, isNot('spoon'));
        expect(guess, isNot('reflection'));
        expect(allowed, contains(guess));
      }
      expect(misses, greaterThan(0));
    });

    test('a later miss stays among the closest words', () {
      const closest = {'ewe', 'wool', 'flock'};
      var misses = 0;
      for (var seed = 0; seed < 40; seed++) {
        final guess = AiPlayer.guessFor(
          'sheep',
          seed: seed,
          clue: 'lamb',
          exchange: 2,
        ).toLowerCase();
        if (guess == 'sheep') continue;
        misses++;
        expect(closest, contains(guess), reason: 'later miss "$guess"');
      }
      expect(misses, greaterThan(0));
    });

    test('misses some answers, and still lands many', () {
      var correct = 0;
      const trials = 300;
      for (var seed = 0; seed < trials; seed++) {
        if (AiPlayer.guessFor('rainbow', seed: seed).toLowerCase() ==
            'rainbow') {
          correct++;
        }
      }
      final rate = correct / trials;
      expect(rate, greaterThan(0.56));
      expect(rate, lessThan(0.80));
    });

    test('looksForSeats keeps hair/glasses/hat/outfit unique in a match', () {
      final looks = AiPlayer.looksForSeats('game-video23', [
        (role: 'A1', name: 'Greg'),
        (role: 'A2', name: 'Buddy'),
        (role: 'B1', name: 'Rosie'),
        (role: 'B2', name: 'Pearl'),
      ]);
      expect(looks.length, 4);
      final hairs = looks.values.map((c) => c.hair).whereType<String>().toList();
      expect(hairs.toSet().length, hairs.length);
      final outfits =
          looks.values.map((c) => c.outfit).whereType<String>().toList();
      expect(outfits.toSet().length, outfits.length);
      final glasses =
          looks.values.map((c) => c.glasses ?? '__none__').toList();
      expect(glasses.toSet().length, glasses.length);
      final hats = looks.values.map((c) => c.hat ?? '__none__').toList();
      expect(hats.toSet().length, hats.length);
      // Stand-ins get their own hair colour, and never white — a table of
      // white-haired stand-ins reads as the bug Ronna reported, not a choice.
      final colors =
          looks.values.where((c) => c.hair != null).map((c) => c.hairColor);
      expect(colors, everyElement(isNotNull));
      expect(colors, isNot(contains('white')));
      expect(colors.toSet().length, colors.length);
      // Stable for the same salt.
      final again = AiPlayer.looksForSeats('game-video23', [
        (role: 'A1', name: 'Greg'),
        (role: 'A2', name: 'Buddy'),
        (role: 'B1', name: 'Rosie'),
        (role: 'B2', name: 'Pearl'),
      ]);
      expect(again['B1']!.hat, looks['B1']!.hat);
      expect(again['B2']!.hat, looks['B2']!.hat);
      expect(again['B1']!.hat, isNot(equals(again['B2']!.hat)));
    });

    test('fillNamesForGame varies by game id and skips taken names', () {
      final a = AiPlayer.fillNamesForGame('game-aaa', count: 3, taken: ['Greg']);
      final b = AiPlayer.fillNamesForGame('game-bbb', count: 3, taken: ['Greg']);
      expect(a.length, 3);
      expect(b.length, 3);
      expect(a.toSet().length, 3);
      expect(a, isNot(contains('Greg')));
      expect(a, isNot(equals(b)));
      expect(
        AiPlayer.fillNamesForGame('game-aaa', count: 3, taken: ['Greg']),
        a,
      );
    });
  });
}
