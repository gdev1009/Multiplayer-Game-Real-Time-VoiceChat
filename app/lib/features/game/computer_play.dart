/// Computer stand-in pacing for every table.
///
/// They miss some answers, and some turns take a little longer, so they sit
/// between too sharp and too lost. There is no player-facing choice.
class ComputerPlay {
  const ComputerPlay._();

  /// Share of guesses that name the secret word. A miss still answers the clue.
  static const double guessAccuracy = 0.68;

  /// Pause before this seat speaks. The same turn always waits the same
  /// length, so a retry does not restart the clock.
  static Duration pauseFor({
    required int wordIndex,
    required int exchangeCount,
    required bool guessing,
    required bool afterWrong,
  }) {
    const baseMs = 10000;
    const extraMs = 3000;
    const slowAt = 0.38;
    final roll = _roll(wordIndex, exchangeCount, guessing ? 1 : 0);
    final slow = roll < slowAt ? extraMs : 0;
    final read = afterWrong ? 2000 : 0;
    return Duration(milliseconds: baseMs + slow + read);
  }

  static double _roll(int wordIndex, int exchange, int kind) {
    var h = 2166136261 ^ (wordIndex * 131) ^ (exchange * 17) ^ (kind * 97);
    h = (h * 16777619) & 0x7fffffff;
    return (h % 1000) / 1000.0;
  }
}
