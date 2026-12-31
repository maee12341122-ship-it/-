/// Ads are intentionally excluded from the initial Google Play release.
/// Keep this API as a no-op so puzzle screens retain their existing flow.
/// AdMob can be reintroduced in a separately reviewed release later.
class RewardedHintAds {
  RewardedHintAds._();

  static const bool adsEnabled = bool.fromEnvironment(
    'LUGHZ_ADS_ENABLED',
    defaultValue: false,
  );
  static const int interstitialEveryCompletedLevels = 10;

  static bool get canRequestAds => false;
  static bool get canRequestInterstitial => false;

  static Future<void> initialize() async {}

  static Future<void> showMilestoneInterstitial({
    required int completedLevels,
  }) async {}

  static Future<bool> showSecondHintReward({
    required String levelId,
  }) async => false;

  static Future<bool> get privacyOptionsRequired async => false;

  static Future<void> showPrivacyOptions() async {}
}
