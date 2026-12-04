# PolaroidMe

A simple iOS demo app that turns a photo into a Polaroid-style print using Apple Private Cloud Compute

## Features

- Convert photos into classic Polaroid format with a white border, a handwritten caption and a film look chosen for each photo
- Clean, native SwiftUI interface

## Requirements

- iOS 27.0+ on a device that supports Apple Intelligence, with Apple Intelligence turned on
- Xcode 27.0+
- The `com.apple.developer.private-cloud-compute` entitlement on the app's App ID

## Technology Stack

- **SwiftUI** - Native iOS UI framework
- **FoundationModels** (`PrivateCloudComputeLanguageModel`) - Apple's Private Cloud Compute model
- **Core Image / Core Graphics** - On-device rendering of the film look and frame

## How it works

Private Cloud Compute can look at images but does not generate them. So the app works in two steps:

1. The photo and the chosen style (Aged, Retro or Dreamy) go to Private Cloud Compute. PCC returns a `PolaroidRecipe`: white balance, saturation, contrast, exposure, fade, grain, vignette, light leak, wear and a short caption, tuned to that photo.
2. `PolaroidRenderer` applies the recipe on device with Core Image, then draws the age marks, the Polaroid border and the caption.

No third-party SDKs or API keys. Requests go only to Apple's Private Cloud Compute, which doesn't keep your data.

## Xcode Cloud

The `PolaroidMe` scheme is shared, and `ci_scripts/ci_post_xcodebuild.sh` writes TestFlight "What to Test" notes from recent commits for archived builds.

The workflows themselves live in App Store Connect, not in this repo:

| | **PR** | **Deploy** |
| --- | --- | --- |
| Start condition | Pull request changes, any source branch into `main` | Branch changes on `main` (a merged PR) |
| Actions | Build and Test `PolaroidMe` on an iOS 27 simulator | Test on an iOS 27 simulator, then Archive iOS for App Store Connect |
| Post-actions | GitHub status check on the PR | Upload to App Store Connect and TestFlight internal testing |
| Other | Auto-cancel superseded builds | Auto-cancel superseded builds |

Xcode Cloud uploads the build but doesn't send it to App Review; pick the build for a version in App Store Connect and submit it there (or with `asc`).

To block merging until the PR workflow passes, add its check as required in the GitHub branch protection for `main`.

Signing is cloud-managed, so the App ID needs the Private Cloud Compute capability turned on.

## License

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
