# Google Play Store Launch Kit — TinkerForge 3D: Relic Restore

**Package ID:** `com.vasurachhadiya.tinkerforge3d`  
**Studio:** `vasurachhadiya` (separate IP from *Clockwork Breach*)  
**Privacy Policy Target URL:** `https://vasurachhadiya.github.io/tinkerforge3d-privacy/`  
**Source File:** `docs/privacy-policy/index.html`

---

## 1. Store Listing Copy (ASO Ready)

- **App Title (30 chars max):** `TinkerForge 3D: Relic Restore` (29 chars)
- **Short Description (80 chars max):** `Disassemble, scrub rust, tune gears & test-run 32 sunlit 3D clockwork relics!` (77 chars)
- **Long Description:**
  Step into a sunlit artisan watchmaker studio where forgotten brass relics await your hands.
  
  **TINKERFORGE 3D: Relic Restore** is a tactile 3D mechanical puzzle and restoration game built for smooth play on every Android phone — from budget 2–3 GB devices to 120 Hz flagships — and playable completely **offline**.

  **Four Tactile Phases on Every Relic**
  - **Inspect & Disassemble:** Orbit 360°, pinch to zoom, dissolve corroded bolts with Solvent Brush, and unlock layered plates in real dependency order.
  - **Restore & Solve:** Scrub away live oxidation down to gleaming brass, calibrate toothed gear ratios, route steam/power circuits past fragile capacitors, balance gimbal counterweights, and align notched lock tumbler dials.
  - **Precision Reassembly:** Magnetically snap every restored piece back in reverse order with harmonic chimes and crisp haptic detents.
  - **Live Physics Test Run:** Pull the brass **IGNITE / TEST** lever! Watch gears spin, wings flap, and lights glow for a 3-Star Restoration Certificate — or laugh as a loose bolt sputters and pops free!

  **32 Handcrafted Blueprints Across 4 Chapters**
  1. *Horology Desk* — Pocket Watch, Mechanical Owl, Boss: **Grand Chronometer**
  2. *Harbor Brass* — Dive Helmet, Lighthouse Lens, Boss: **Leviathan Compass**
  3. *Sky-Rail Express* — Aero-Propeller, Gyro-Pod, Boss: **Cloud Engine Core**
  4. *Automata Vault* — Clockwork Songbird, Orrery Planetarium, Boss: **Sovereign Orrery**

  **Sky-Workshop Island & Extra Modes**
  - Showcase restored relics on a floating sunlit 3D island earning passive coins offline (up to 8h).
  - Upgrade Magnetic Wrench, Ultrasonic Brush, Precision Driver, Terraces & Workbench Skins.
  - **Daily Blueprint**, **Salvage Rush**, and **Photo / Inspect Mode** with lighting presets!
  - All 32 campaign relics are 100% beatable free with optional rewarded hints and capped ads.

---

## 2. Visual Asset Specs

| Asset | Dimensions | Spec |
|---|---|---|
| **App Icon** | 512 × 512 PNG (32-bit, no alpha) | Render from `res://icon.svg`: sunlit brass gear + teal enamel bezel + copper dial center |
| **Feature Graphic** | 1024 × 500 PNG/JPG | Left: Sovereign Orrery gleaming on walnut bench in golden morning sun. Right: bold cream/brass logo *TINKERFORGE 3D* |
| **Screenshot 1** | 1080 × 1920 or 1080 × 2340 | Hero disassembled relic floating exploded bolts with warm studio sunlight ("Unscrew Every Layer") |
| **Screenshot 2** | Portrait | Live Rust Scrub dissolving rust to gleaming specular brass ("Scrub Oxidation to Gleam") |
| **Screenshot 3** | Portrait | Gear Train / Steam Circuit puzzle modal over blurred workbench ("5 Mechanical Sub-Puzzles") |
| **Screenshot 4** | Portrait | Pull IGNITE / TEST lever with sparks, steam & glowing core ("Test-Run Live Physics!") |
| **Screenshot 5** | Portrait | Floating Sky-Workshop Island with restored relics & windmill ("Build Your Sky-Workshop") |
| **Screenshot 6** | Portrait | Chapter Browser showing 4 chapters / 32 relics / Boss crowns ("32 Relics • Play Offline") |

---

## 3. Google Play Data Safety Matrix (Matches Implemented SDKs)

| Data Type | Collected | Shared | Purpose | Ephemeral / Optional |
|---|---|---|---|---|
| **Device or other IDs (Advertising ID)** | Yes (via AdMob SDK only) | Yes (Google AdMob) | Advertising, fraud prevention | Consent-gated / Non-personalized default |
| **Purchase history / Order tokens** | Yes (via Play Billing 9.x) | No (processed by Google) | App functionality (IAP / Restore) | Optional (only if user purchases) |
| **App interactions (ad views)** | Yes (via AdMob SDK) | Yes (Google AdMob) | Advertising, analytics | Non-personalized / UMP gated |
| **Name, Email, Phone, Location, Contacts, Photos, Audio** | **No** | **No** | — | — |
| **Gameplay saves & local FPS ring buffer** | Local device only | No | Offline gameplay | Deleted on uninstall |

- **Data encrypted in transit:** Yes (Google Play Billing & AdMob HTTPS/TLS).
- **Can users request data deletion:** Local progress is erased via uninstall / Clear Storage; privacy contact listed in Privacy Policy.

---

## 4. Content Rating Guidance (IARC)
- Violence / Gore / Gambling / Real-money chance / Profanity / User-to-User chat: **None**
- In-app purchases: **Yes** (optional cosmetic/hint/remove-ads)
- Ads: **Yes** (Google AdMob, G/PG safe ratings)
- Expected Rating: **PEGI 3 / Everyone (E)**

---

## 5. 14-Day Closed Testing Runbook (Personal Developer Account Requirement)

1. **Upload First Signed `.aab` to Closed Testing Track** (never internal only — must be *Closed Testing*).
2. **Recruit 16–20 Real Testers** (Play requires **12+ continuous opted-in testers** for **14 consecutive days**; buffer protects against dropouts).
   - Mix budget 2–3 GB RAM Android phones, mid-range 4–6 GB devices, and 90/120 Hz flagships.
3. **Day 1–3 Check:** Verify every tester clicks the opt-in link, installs from Play Store, plays at least Levels 1–3, and tests offline airplane mode + Test Run ignition.
4. **Day 4–7 Feedback Update:** Collect feedback on touch hitboxes, scrub sensitivity, font size on small 16:9 screens, and Pre-launch Report crashes/ANRs. Push **at least 1 feedback-driven update** (`versionCode = 2`).
5. **Pre-launch Report Triage:** Fix any Robo test crash, strict-mode violation, or 16 KB alignment warning in Play Console.
6. **Day 14+ Production Access Questionnaire (Sample Answers):**
   - *How did you recruit testers?* Friends, family, and indie mobile game QA peers using diverse Android devices (Android 9–16, budget through flagship).
   - *What feedback did you act on?* Tuned touch hitboxes on small fasteners, balanced rust scrub speed & camera zoom limits, refined Low-tier shadow/particle budgets for 2–3 GB RAM phones, and shipped `v1.0.1` (`versionCode 2`).
   - *How is the app ready for production?* Verified 32/32 relic solvability, 48,000 automated bot runs, 16 KB ELF alignment, Play Billing 9.x pending-purchase handling, AdMob UMP consent + DPDP Under-18 Safe Mode, and clean Pre-launch Report.
