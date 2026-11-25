# Universal AdMob Policy & Monetization Standard (All Applications & Games)

> **Mandatory Standard:** Every mobile game and application in our portfolio (Godot, Flutter, Android Native) **MUST** strictly follow this configuration to prevent Google AdMob invalid-traffic / ad-placement policy violations and ensure a smooth player/user experience.

---

## 1. Required Configuration Table

| Setting | Recommended Configuration | Mandatory Implementation Rule |
| :--- | :--- | :--- |
| **Interstitial frequency** | **Every 3 completed levels** (or 3 completed primary user actions) | Increment a counter only on completed levels (`INTERSTITIAL_EVERY_N_LEVELS = 3`). Reset counter to `0` only when an interstitial is actually shown. |
| **Minimum interval between interstitials** | **120 seconds** | Track `last_interstitial_unix_sec`. Block any interstitial if `(now_sec - last_interstitial_unix_sec) < 120.0`. |
| **Maximum interstitials per hour** | **10** | Maintain a rolling 3600-second timestamp array (`interstitial_timestamps_sec`). Prune entries older than `now_sec - 3600.0` and block if `size() >= 10`. |
| **Banner** | **One per screen, away from controls** | Never mount more than 1 banner view at a time (`banner_visible_on_screen` guard). Keep a clear margin away from interactive buttons, drag zones, and navigation bars. |
| **Banner refresh** | **AdMob-managed automatic refresh** | **Never** write manual timers or loops in app code to reload/refresh banners. Configure refresh intervals strictly in the Google AdMob Console. |
| **Rewarded ads** | **User-initiated only** | Only trigger rewarded ads when the user explicitly taps an opt-in button (e.g., `"Watch Ad +5 Coins"`). Never auto-play a rewarded ad. Button must be hidden unless ad is loaded. |
| **First-level interstitial** | **Disabled** | If `completed_level <= 1`, return immediately. Level 1 completion must never show or count toward an interstitial. |
| **Ads during gameplay** | **Disabled** | Set `gameplay_active = true` when a level/match starts. While `gameplay_active == true`, hide all banners and block all interstitial/rewarded triggers until the match finishes (`gameplay_active = false`). |
| **Development and testing** | **Test ads only** | Whenever running in debug mode (`OS.is_debug_build()`) or before production release (`use_test_ads_in_dev = true`), **always** use Google's official Test Ad Unit IDs. |
| **Failed ad loading** | **Retry with exponential backoff** | Never retry failed ad loads in a tight loop. Use `delay = min(64.0, 2.0 * pow(2.0, attempt)) + random_jitter(0.0, 0.75)` up to a maximum of `6` attempts (`2s → 4s → 8s → 16s → 32s → 64s`). |
| **Paid / Subscribed / Ad-Free Users** | **Zero Ads** | If the user purchased `Remove Ads` or has an active subscription, `is_ad_free()` must return `true`, hiding banners and disabling all interstitials immediately. |
