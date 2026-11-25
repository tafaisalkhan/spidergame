# Spider War - Project Guidelines & AdMob Anti-Suspension Rules

> **CRITICAL MANDATORY POLICY:** The user's Google AdMob account was previously suspended for 29 days.
> We must strictly adhere to the following 10 AdMob rules in this project:

1. **Interstitial Frequency:** Every 3 completed levels (`INTERSTITIAL_EVERY_N_LEVELS = 3`). Never on failure or every level.
2. **First-Level Guard:** Level 1 completion must NEVER show or count toward an interstitial (`completed_level <= 1: return`).
3. **Minimum Interval Between Interstitials:** 120 seconds (`MIN_INTERSTITIAL_INTERVAL_SEC = 120.0`).
4. **Maximum Interstitials Per Hour:** 10 maximum per rolling hour (`MAX_INTERSTITIALS_PER_HOUR = 10`).
5. **No Ads During Gameplay:** Banners and interstitials are strictly forbidden while gameplay is active (`gameplay_active == true`).
6. **Rewarded Ads User-Initiated Only:** Buttons must be completely hidden (`visible = false`) unless `is_rewarded_ready() == true`. Never auto-play.
7. **Banners:** AdMob-managed automatic console refresh only. No game timers.
8. **Failed Load Backoff:** Exponential backoff (`2s -> 4s -> 8s -> 16s -> 32s -> 64s`).
9. **Remove Ads:** Purchased `Remove Ads` suppresses all banners and interstitials immediately.
10. **Test Ads in Development:** Always use test IDs during development and debug builds.
