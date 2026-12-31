# MathProofBound

MathProofBound is a native macOS workbench for positive, coprime integer triples with `a + b = c` and `a ≤ b`. Choose which primes may divide the three numbers, then search up to a cutoff.

Open `ProofBound.xcodeproj` and run the **ProofBound** scheme. The app starts with primes 2, 3, and 5 and searches to the published maximum of 128. Select any solution to inspect its factors and greatest common divisor. Use **Export report** to save the completed run, its coverage, and any source citation.

Choose **Walk me through it** in the main window or Help menu to run the first example at 127, raise the cutoff to 128, and see exactly why the proof status changes.

## How verification works

The search generates every integer using the allowed primes through the selected cutoff, enumerates candidate pairs, and checks the sum and coprimality. The published cutoffs in the table can be cross-checked against [von Känel and Matschke’s S-unit results](https://bmatschke.github.io/solving-classical-diophantine-equations/#data-for-s-unit-equations).

| Allowed primes | Published maximum c | Solutions |
|---|---:|---:|
| 2, 3 | 9 | 4 |
| 2, 3, 5 | 128 | 17 |
| 2, 3, 5, 7 | 4,375 | 63 |
| 2, 3, 5, 7, 11 | 18,225 | 190 |

The global verification badge requires a completed search through a known cutoff and agreement with the expected count and largest total. The app derives its own cutoff for two-prime sets, as described below. Other prime sets without a supported rule are reported through the selected cutoff. The GLn repo’s general effective abc result is a separate route.

The macOS target includes an app icon and App Sandbox configuration with user-selected report-folder access. Set your signing team and confirm the bundle ID before distribution. App Store submission is pending.

## Derived cutoff for two primes

For any two distinct allowed primes, the app derives a stopping cutoff without a solution table. If both primes are odd, parity rules out every triple. With 2 and an odd prime q, pairwise coprimality forces one addend to be 1. Factoring qⁿ ± 1 reduces the remaining cases to testing whether q − 1 or q + 1 is a power of two, plus the exceptional triple 1 + 8 = 9 when q = 3.

Choose **Derived cutoff · 2, 31** to see the argument. Because 30 is not a power of two and 32 is, the cutoff is 32 and the full list is 1 + 1 = 2 and 1 + 31 = 32. Expand **Why this cutoff holds** or export a report to read all the steps. The independently enumerated results must agree with the derived count and largest total before the app marks the search complete.

## Compare and save searches

Open a completed search and choose **Compare cutoffs**. With the 2 and 31 example, the app suggests 31 against the completed cutoff of 32. The comparison lists the additional triples and the proof status at each cutoff. **Export both runs** writes the difference and both evidence reports to one text file.

Use **Save comparison** in the comparison window or **Saved → Save completed search** in the workspace. Saved entries keep the prime set and cutoffs on this Mac. Reopening one reruns the search so its solutions and evidence reflect the current engine.

## Math Bridge

Open **Math Bridge** from the workspace or the Explore menu. Enter integer coefficients for the short Weierstrass equation, and choose a prime from 5 to 997 with nonsingular reduction of the model. The workspace follows the same data through an exact point count, the Frobenius polynomial, its symmetric square, and a local Euler factor in arithmetic normalization.

Select a stage or use **Play bridge** to see the route in order. Export a PNG diagram or an evidence report with the computations and Lean source links. The global automorphic statements are linked as sources with application conditions. The workspace computes a single local example.
