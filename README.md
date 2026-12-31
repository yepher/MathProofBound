# MathProofBound

MathProofBound is a native macOS workbench for positive, coprime integer triples with `a + b = c` and `a ≤ b`. Choose which primes may divide the three numbers, then search up to a cutoff.

Open `ProofBound.xcodeproj` and run the **ProofBound** scheme. The app starts with primes 2, 3, and 5 and searches to the published maximum of 128. Select any solution to inspect its factors and greatest common divisor. Use **Export → Evidence report** to save the completed run, its coverage, and any source citation.

The first time the app opens, a welcome screen offers the walkthrough, the challenges, or the main window. Choose **Help → Welcome** to see it again.

Choose **Explore → Walk me through it** in the main window, or use the Help menu, to run the first example at 127, raise the cutoff to 128, and see exactly why the proof status changes.

Click **Check my sum** under the search boxes to type a sum of your own. The app says whether it belongs in the search and names every rule it breaks. For example, `6 + 10 = 16` fails because 6 and 10 can both be divided by 2.

Run the tests with Product → Test in Xcode, or from Terminal:

```sh
xcodebuild -project ProofBound.xcodeproj -scheme ProofBound test
```

The Xcode project is generated from `project.yml`. After adding or removing files, run `xcodegen generate`.

## macOS updates and GitHub releases

The **ProofBoundGitHub** scheme builds a direct download with Sparkle. Use **MathProofBound → Check for Updates…** for a manual check or use **Settings** to control background checks and automatic installation. The **ProofBound** scheme is the Mac App Store build. The App Store handles its updates.

The GitHub build reads the signed `appcast.xml` attached to the latest stable [GitHub release](https://github.com/yepher/MathProofBound/releases). For unauthenticated clients this feed becomes available when the repository is public and a release includes both assets.

### Prepare a public GitHub release

1. Raise `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `project.yml`, then run `xcodegen generate`. The build number must increase on every update.
2. In Xcode, select **ProofBoundGitHub**, set the signing team, and archive the app. Export with a Developer ID Application certificate. Use Xcode's notarization flow, or submit an archive with `xcrun notarytool` and staple the approved ticket to `MathProofBound.app` with `xcrun stapler staple`. If you use an [Apple app-specific password](https://support.apple.com/en-us/102654), use it only for notarization and store it in a Keychain profile via `xcrun notarytool store-credentials MathProofBound`. [Apple notarization guide](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)
3. Download the [Sparkle release tools](https://github.com/sparkle-project/Sparkle/releases/tag/2.11.2). The private update-signing key is held in the macOS Keychain under the Sparkle account `MathProofBound`. Use the same key for subsequent releases. Only its public key is in the app.
4. Package the exported, notarized app and generate the signed feed with the helper:

   ```sh
   scripts/prepare-github-update.sh /path/to/MathProofBound.app /path/to/Sparkle/bin build/github-release
   ```

5. Create a draft GitHub release tagged `v<MARKETING_VERSION>`, attach the generated ZIP and `appcast.xml`, then publish it as the latest stable release. Keep both assets together for every stable release. An older GitHub build can then check and install the update.

## Challenges

Choose **Challenges** in the main window for ten short puzzles. Each one asks for a prediction, runs the search or the curve comparison, then asks whether you can stop there and why. Best scores are saved on this Mac, and any challenge can be replayed.

Counts, stopping verdicts, and best sums are computed by the same code as the rest of the app. To add a challenge, edit `Challenge.all` in `ProofBound/Challenge.swift` and add its expected answers to `ChallengeTests`.

### Share a challenge

1. In Challenges, click **New**. Choose the primes and the largest total, write an introduction, and add a question of your own if you like.
2. Click **Share…** to save a `.mathchallenge` file, then send it to students. They double-click it or use **Open file…**.
3. After finishing, students click **Hand in answers**, add their name and reasoning, and save a text file to send back.

The file holds only what the author wrote. The app computes the sum count and the stopping verdict on each student’s Mac, so those answers can’t be wrong in the file. It can’t check the author’s own question.

Neither file is protected. A student could open a challenge in a text editor and read the answer to the author’s question, or edit their answers before sending them. Treat the results as classwork, not a secure test.

## How verification works

The search generates every integer using the allowed primes through the selected cutoff, enumerates candidate pairs, and checks the sum and coprimality. The published cutoffs in the table can be cross-checked against [von Känel and Matschke’s S-unit results](https://bmatschke.github.io/solving-classical-diophantine-equations/#data-for-s-unit-equations).

| Allowed primes | Published maximum c | Solutions |
|---|---:|---:|
| 2, 3 | 9 | 4 |
| 2, 3, 5 | 128 | 17 |
| 2, 3, 5, 7 | 4,375 | 63 |
| 2, 3, 5, 7, 11 | 18,225 | 190 |

The global verification badge requires a completed search through a known cutoff and agreement with the expected count and largest total. The app derives its own proven cutoff for two-prime sets, for 2 alone, and for any set without 2, as described below. Every other prime set gets a conditional cutoff, which never earns the verification badge. The GLn repo’s general effective abc result is a separate route.

The macOS target includes an app icon and App Sandbox configuration with user-selected report-folder access. Set your signing team and confirm the bundle ID before distribution. App Store submission is pending.

## Derived cutoff for two primes

For any two distinct allowed primes, the app derives a stopping cutoff without a solution table. If both primes are odd, parity rules out every triple. With 2 and an odd prime q, pairwise coprimality forces one addend to be 1. Factoring qⁿ ± 1 reduces the remaining cases to testing whether q − 1 or q + 1 is a power of two, plus the exceptional triple 1 + 8 = 9 when q = 3.

Choose **Derived cutoff · 2, 31** to see the argument. Because 30 is not a power of two and 32 is, the cutoff is 32 and the full list is 1 + 1 = 2 and 1 + 31 = 32. Expand **Why this cutoff holds** or export a report to read all the steps. The independently enumerated results must agree with the derived count and largest total before the app marks the search complete.

## One prime and odd primes

If 2 is not an allowed prime, a, b, and c are all odd. The sum of two odd integers is even, so there are no solutions at any size. If 2 is the only allowed prime, the full list is 1 + 1 = 2.

## Conditional cutoff

For every other prime set, the app offers a cutoff that depends on an unproven bound: `c < rad(abc)²`, where `rad(abc)` is the product of the distinct primes dividing the three numbers. Since only the allowed primes can appear, every solution would then lie below the square of their product. For 2, 3, and 7, that is 42² = 1,764.

This bound is sharper than the general abc statement, which allows exceptions up to a constant, so a proof of abc alone does not establish it. A search that reaches this cutoff is marked **Complete if c < rad(abc)² holds**, and the report states the assumption.

Searches accept cutoffs up to 1,000,000,000 and stop with a message if they need more than 100,000 allowed integers.

## Quality scores

Each solution has an abc quality, `log c / log rad(abc)`. Above 1, `c` is larger than the product of the distinct primes dividing the three numbers, which is unusual. For example, 3 + 125 = 128 scores 1.427, since `rad(abc)` is 30.

Click **Quality** in the table to sort by it, or switch to **Chart** to plot quality against `c`. Select a row or a dot to see how the score was computed. Exported search reports include every score.

## Lean proofs

Choose **Export → Lean proof** to save the current result as a Lean 4 file. It uses no library beyond Lean itself. If [Lean](https://lean-lang.org) is installed, check it with:

```sh
lean "MathProofBound proof.lean"
```

No errors means every proof was accepted. Every file proves that each listed solution is valid and that none is missing up to a stated limit. What it says beyond that limit depends on the primes:

| Allowed primes | Claim about larger totals |
|---|---|
| No 2 in the list | Proved: there are no solutions |
| 2 alone, or 2 and one odd prime, searched to the cutoff | Proved: the list is complete |
| Sets with a published list, searched to the cutoff | Complete if the published bound holds, stated as an assumption |
| Other sets, searched to the conditional cutoff | Complete if the unproven bound holds, stated as an assumption |
| Any search that stops short | No claim |

Checking gets slow as the list of allowed numbers grows, so the app exports files with at most 400. That rules out the full list for 2, 3, 5, 7, and 11, which needs 657. The files were tested with Lean 4.34.1.

The test suite checks exports with Lean when you point it at a copy. Otherwise those tests are skipped:

```sh
TEST_RUNNER_LEAN=/path/to/lean xcodebuild -project ProofBound.xcodeproj -scheme ProofBound test
```

## Compare and save searches

Open a completed search and choose **Compare cutoffs**. With the 2 and 31 example, the app suggests 31 against the completed cutoff of 32. The comparison lists the additional triples and the proof status at each cutoff. **Export both runs** writes the difference and both evidence reports to one text file.

Use **Save comparison** in the comparison window or **Saved → Save completed search** in the workspace. Saved entries keep the prime set and cutoffs on this Mac. Reopening one reruns the search so its solutions and evidence reflect the current engine.

## Math Bridge

Open **Math Bridge** from the Explore menu. Enter integer coefficients for the short Weierstrass equation, and choose a prime from 5 to 997. The workspace follows the same data through an exact point count, the Frobenius polynomial, its symmetric square, and a local Euler factor in arithmetic normalization.

At a prime that divides the discriminant, the curve breaks. The app says whether it has a split crossing, a non-split crossing, or a cusp, and shows the number it leaves behind: 1, −1, or 0. For `y² = x³ − x + 1`, click **See it break at 23**. This follows the [worked example in the gln guide](https://github.com/yepher/gln/blob/main/gln-for-dummies/understanding_gln.md#what-happens-at-the-exceptional-primes). At a cusp the app stops before the symmetric square, which needs more than the point count.

Select a stage or use **Play bridge** to see the route in order. Export a PNG diagram or an evidence report with the computations and Lean source links. The global automorphic statements are linked as sources with application conditions. The workspace computes a single local example.

### Curve of a solution

Select a solution and click **See its curve**. The app builds the Frey curve `y² = x(x − a)(x + b)`. Its roots `0`, `a`, and `−b` are apart by `a`, `b`, and `c`, so an odd prime makes two of them collide exactly when it divides one of the three numbers.

At each break the window says whether the crossing is split, which gives the number 1, or non-split, which gives −1.

The window counts points at small odd primes and at every prime up to 997 that breaks the curve. It also compares the curve with the app’s six waves at primes up to 997. A few small sums match one, such as `1 + 1 = 2` (level 32) and `1 + 15 = 16` (level 15). Others, such as `9 + 16 = 25`, match only after **Swap a and b**, which gives a different curve.

**Its own wave** builds a wave for the curve from its point counts. At a smooth prime `p`, the coefficient is `p + 1 − N`. Broken primes and the prime 2 have their own rules, and the rest follow from the primes. Because the wave comes from the curve, agreeing with the counts would show nothing. Instead, the app checks a symmetry the counts don’t build in, `f(−1/(Nz)) = ±N z² f(z)`, where `N` is the level. **Change one number** adds 1 to a single coefficient and shows the symmetry break. Passing is strong numerical evidence, not a proof. Curves that would need more than 60,000 coefficients are not built.

### Curve and wave match

Choose **See the match** in Math Bridge, or **Open Curve and Wave Match** in the Explore menu. The app compares two separately computed lists for primes from 5 to 997:

- **Curve:** `p + 1 − N`, from counting the `N` points on an elliptic curve modulo `p`.
- **Wave:** the coefficient of `q^p` in a modular form, found by multiplying out its eta product.

Six pairs are included, at levels 11, 14, 15, 27, 32, and 36. Each of these levels has one weight-two newform, and it has a short product formula. Primes dividing either level are left out. Pick a wave from a different level to see the match fail. Wrong pairs among levels 27, 32, and 36 still agree fairly often, mostly because both values are 0 at many primes.

The app checks the listed primes only. The match at larger primes relies on the published modularity theorem, which the app does not prove. **Export report** saves every value and states this scope.
