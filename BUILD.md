# Building MathProofBound

See the [README](README.md) for what the app does and how to use it.

## Build and run

Open `ProofBound.xcodeproj` in Xcode and run the **ProofBound** scheme.

The Xcode project is generated from `project.yml`. After adding or removing files, run `xcodegen generate`.

There are two schemes:

- **ProofBound** is the Mac App Store build. The App Store handles its updates.
- **ProofBoundGitHub** is the direct download, with Sparkle for updates.

## Run the tests

Run the tests with Product → Test in Xcode, or from Terminal:

```sh
xcodebuild -project ProofBound.xcodeproj -scheme ProofBound test
```

The test suite checks exports with Lean when you point it at a copy. Otherwise those tests are skipped:

```sh
TEST_RUNNER_LEAN=/path/to/lean xcodebuild -project ProofBound.xcodeproj -scheme ProofBound test
```

## Add a challenge

Edit `Challenge.all` in `ProofBound/Challenge.swift` and add its expected answers to `ChallengeTests`.

## Signing and the App Store

The macOS target includes an app icon and App Sandbox configuration with user-selected report-folder access. Set your signing team and confirm the bundle ID before distribution. App Store submission is pending.

## GitHub updates

The GitHub build reads the signed `appcast.xml` attached to the latest stable [GitHub release](https://github.com/yepher/MathProofBound/releases). For unauthenticated clients this feed becomes available when the repository is public and a release includes both assets.

## Prepare a public GitHub release

1. Raise `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `project.yml`, then run `xcodegen generate`. The build number must increase on every update.
2. In Xcode, select **ProofBoundGitHub**, set the signing team, and archive the app. Export with a Developer ID Application certificate. Use Xcode's notarization flow, or submit an archive with `xcrun notarytool` and staple the approved ticket to `MathProofBound.app` with `xcrun stapler staple`. If you use an [Apple app-specific password](https://support.apple.com/en-us/102654), use it only for notarization and store it in a Keychain profile via `xcrun notarytool store-credentials MathProofBound`. [Apple notarization guide](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)
3. Download the [Sparkle release tools](https://github.com/sparkle-project/Sparkle/releases/tag/2.11.2). The private update-signing key is held in the macOS Keychain under the Sparkle account `MathProofBound`. Use the same key for subsequent releases. Only its public key is in the app.
4. Package the exported, notarized app and generate the signed feed with the helper:

   ```sh
   scripts/prepare-github-update.sh /path/to/MathProofBound.app /path/to/Sparkle/bin build/github-release
   ```

5. Create a draft GitHub release tagged `v<MARKETING_VERSION>`, attach the generated ZIP and `appcast.xml`, then publish it as the latest stable release. Keep both assets together for every stable release. An older GitHub build can then check and install the update.
