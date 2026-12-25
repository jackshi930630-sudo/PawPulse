# PawPulse 🐾

A native **iOS 17+ SwiftUI + SwiftData** app for tracking your dogs' health, with on-device intelligence (**Early Wellness Alert**), offline-first storage, and optional **iCloud + family sharing** via CloudKit.

## Features
- **Multi-dog profiles**: photo, breed, age, sex/neutered, microchip, insurance, target weight range
- **Medications & preventatives**: schedules (daily / twice daily / weekly / monthly / quarterly / as needed), one-tap dose logging with "logged by", local reminders, refill dates
- **Vet visits & vaccinations**: visit history with costs and follow-ups; vaccine status (Up to Date / Due Soon / Overdue) with renewal reminders
- **Daily care logs**: meals (amount + % eaten), water (ml / fl oz / cups), potty & stool quality, walks, mood/energy, grooming
- **Weight charts** (Swift Charts) with target band, plus symptom and allergy tracking
- **Contacts**: one-tap emergency calls, Apple Maps directions, ASPCA Poison Control
- **Vet Health Summary PDF**: live preview, then share, AirDrop or print
- **PawPulse Insights: Early Wellness Alert**: compares each dog to *its own* baseline, scores it with personal logistic regression (upgrading to a tiny MLP once it beats LR), and always lets hard safety rules override the model. See [`PawPulse/Insights/README_Insights.md`](PawPulse/Insights/README_Insights.md).
- **Ask PawPulse (photo Q&A)**: take or pick a photo, ask a question, optionally attach your dog's compact health profile (allergies, active meds, recent symptoms & diagnoses), and get a concise Gemini multimodal answer via Firebase AI Logic (gracefully falls back until configured). See [`docs/ASK_PAWPULSE_SETUP.md`](docs/ASK_PAWPULSE_SETUP.md).
- **Storage modes**: On-Device Only, or iCloud + Family Sync (CloudKit private DB + `CKShare` household invites), with automatic local fallback
- **Custom photo backgrounds**: bundled default photo with frosted-glass cards on every screen, plus Settings controls to pick any photo, tune blur/dim, reset, or switch to a plain background
- JSON backup export, a demo pack (Milo & Luna with 45 days of history), and onboarding

## Getting started (on a Mac)
Requirements: macOS with **Xcode 15+**, plus [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
brew install xcodegen
cd PawPulse
xcodegen generate        # creates PawPulse.xcodeproj from project.yml
open PawPulse.xcodeproj
```

1. Select the **PawPulse** target, then **Signing & Capabilities**, and choose your Team.
2. Run on an iPhone simulator (iOS 17+). On first launch, pick **Explore with Demo Pack** to see everything populated. Luna shows a "Watch" wellness alert.
3. Run the tests with **⌘U** (`PawPulseModelTests`, `WellnessEngineTests`).

### Enabling iCloud + Family Sharing (optional)
1. In **Signing & Capabilities**, confirm the **iCloud** capability is on with **CloudKit**, and **Push Notifications** + **Background Modes → Remote notifications** are enabled.
2. Create or select the container `iCloud.com.pawpulse.doghealth`, or change it in `PawPulse.entitlements` **and** `PersistenceController.cloudKitContainerIdentifier` to match your own bundle ID.
3. Sign into iCloud on the device or simulator, then switch **Settings → Storage & Cloud Sync → iCloud + Family Sync** and relaunch.
4. Before shipping, deploy the CloudKit schema to Production in the CloudKit Console.

Without iCloud configured, the app automatically runs in On-Device mode.

## Project layout
```
PawPulse/
├── App/            PawPulseApp, ContentView (5 tabs), AppState
├── Models/         SwiftData models (CloudKit-safe), enums, Insights models
├── Services/       Persistence, CloudKit sharing, notifications, PDF, backup, demo seeder
├── Insights/       Feature extractor, baselines, LR/MLP, safety rules, engine
├── Theme/          PawPulseTheme + reusable components
├── Views/          Dashboard · Dogs · Care · Health · Insights · Contacts · Settings
└── Resources/      Asset catalogs
PawPulseTests/      Model + wellness engine unit tests
project.yml         XcodeGen spec
```

## Data model rules (keep CloudKit sync working)
- No `@Attribute(.unique)`; every stored property has a default or is optional.
- Every relationship is optional with an explicit inverse. Insights models reference dogs by `dogID: UUID`.
- Enums are stored as raw `String`s with computed wrappers.
- Schema changes must be **additive** (new optional/defaulted fields only).

## Status & caveats
- This code was written in a Linux environment **without a Swift toolchain**. It has been carefully audited but **not yet compiled**, so expect to fix a few small compile errors on the first Xcode build.
- PawPulse Insights is a heads-up tool, **not a diagnosis**. If you're worried about your dog, call your vet.
