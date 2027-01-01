/// Shared rules for fair, consistent stage difficulty.
class LevelRules {
  LevelRules._();

  /// Two wrong attempts are allowed before a short cooldown.
  static const int maxMistakes = 2;

  /// Keep normal play moving; competitive modes may define their own limits.
  static const int wrongAttemptCooldownSeconds = 10;

  /// Time limit in seconds. Higher difficulty means less time.
  static int secondsForDifficulty(int difficulty) => switch (difficulty) {
        1 => 150,
        2 => 130,
        3 => 110,
        4 => 90,
        _ => 75,
      };

  static int remainingAttempts(int mistakes) =>
      (maxMistakes - mistakes).clamp(0, maxMistakes).toInt();
}
