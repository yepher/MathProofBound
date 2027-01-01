# MathProofBound

MathProofBound is a Mac app that finds every sum of a certain kind, then tells you **whether you can be sure none are missing**.

**[Download the latest version](https://github.com/yepher/MathProofBound/releases/latest)** for macOS 14 or later. Under **Assets**, choose the file that starts with `MathProofBound` and ends in `.zip`, open it, and move the app to your Applications folder.

![The main window after searching with primes 2, 3, and 5 up to 128. It lists the solutions with their quality scores, marks all 17 as verified, and shows the factors of 5 + 27 = 32.](docs/images/main-window.png)

## The idea

Pick a few prime numbers, such as 2, 3, and 5. Now use only numbers you can build by multiplying them together: 1, 2, 3, 4, 5, 6, 8, 9, 10, 12, and so on. The number 7 is out, and so is 14, because it needs a 7.

**Which of these numbers add up to another one?**

- `5 + 27 = 32` works: 27 is 3 × 3 × 3, and 32 is 2 × 2 × 2 × 2 × 2.
- `3 + 4 = 7` doesn't, because 7 isn't allowed.
- `2 + 4 = 6` doesn't count, because it is just `1 + 2 = 3` doubled. The numbers being added can't share a prime.

You never run out of numbers to try, but you do run out of sums. With 2, 3, and 5 there are exactly **17**, and the largest is `3 + 125 = 128`.

## The hard part: knowing when to stop

Finding sums is easy. Suppose you check every total up to a million and find nothing new after 128. Maybe the next sum is just past a million. Searching further can't settle that. You need a mathematical reason to stop.

That reason is a **bound**: a number that no sum can go beyond. Search up to the bound, and your list is complete. MathProofBound does the search and tells you how far to trust the result:

| Result | What it means |
|---|---|
| **Complete** | A proof or published result says there is nothing larger to find. |
| **Complete, if…** | The list is complete as long as a rule that nobody has proved turns out to be true. The app names the rule. |
| **Not settled** | The search stopped too early to say. |

## What you can do with it

- **Find the sums** for your own choice of primes, and see why each one counts.
- **See why the search can stop,** or what is missing if it can't.
- **Spot the unusual sums.** `3 + 125 = 128` uses only the primes 2, 3, and 5, which multiply to 30, yet its total is 128. Totals that beat that product are rare. How rare is the subject of a famous problem, the *abc conjecture*.
- **Turn a sum into a curve.** Each sum gives an equation whose graph is a curve, and the odd primes in the sum are exactly the odd primes where that curve breaks. Curves like these were key to proving Fermat's Last Theorem.
- **Check the result elsewhere.** Save it as a file for Lean, a separate program that checks proofs.

You don't need advanced math to start. The sections below go into more detail.

## Getting started

The app starts with primes 2, 3, and 5 and searches to the published maximum of 128. Select any solution to inspect its factors and greatest common divisor. Use **Export → Evidence report** to save the completed run, its coverage, and any source citation.

The first time the app opens, a welcome screen offers the walkthrough, the challenges, or the main window. Choose **Help → Welcome** to see it again.

Choose **Explore → Walk me through it** in the main window, or use the Help menu, to run the first example at 127, raise the cutoff to 128, and see exactly why the proof status changes.

Click **Check my sum** under the search boxes to type a sum of your own. The app says whether it belongs in the search and names every rule it breaks. For example, `6 + 10 = 16` fails because 6 and 10 can both be divided by 2.

## How verification works

In precise terms, the app finds positive, coprime integer triples with `a + b = c` and `a ≤ b`, where only the allowed primes divide the three numbers.

The search generates every integer using the allowed primes through the selected cutoff, enumerates candidate pairs, and checks the sum and coprimality. The published cutoffs in the table can be cross-checked against [von Känel and Matschke’s S-unit results](https://bmatschke.github.io/solving-classical-diophantine-equations/#data-for-s-unit-equations).

| Allowed primes | Published maximum c | Solutions |
|---|---:|---:|
| 2, 3 | 9 | 4 |
| 2, 3, 5 | 128 | 17 |
| 2, 3, 5, 7 | 4,375 | 63 |
| 2, 3, 5, 7, 11 | 18,225 | 190 |

The global verification badge requires a completed search through a known cutoff and agreement with the expected count and largest total. The app derives its own proven cutoff for two-prime sets, for 2 alone, and for any set without 2, as described below. Every other prime set gets a conditional cutoff, which never earns the verification badge. The GLn repo’s general effective abc result is a separate route.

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

## Challenges

Choose **Challenges** in the main window for ten short puzzles. Each one asks for a prediction, runs the search or the curve comparison, then asks whether you can stop there and why. Best scores are saved on this Mac, and any challenge can be replayed.

Counts, stopping verdicts, and best sums are computed by the same code as the rest of the app.

### Share a challenge

1. In Challenges, click **New**. Choose the primes and the largest total, write an introduction, and add a question of your own if you like.
2. Click **Share…** to save a `.mathchallenge` file, then send it to students. They double-click it or use **Open file…**.
3. After finishing, students click **Hand in answers**, add their name and reasoning, and save a text file to send back.

The file holds only what the author wrote. The app computes the sum count and the stopping verdict on each student’s Mac, so those answers can’t be wrong in the file. It can’t check the author’s own question.

Neither file is protected. A student could open a challenge in a text editor and read the answer to the author’s question, or edit their answers before sending them. Treat the results as classwork, not a secure test.

## Updates

In the version downloaded from GitHub, use **MathProofBound → Check for Updates…** for a manual check, or **Settings** to control background checks and automatic installation. The App Store handles updates for the Mac App Store version.

## Building from source

See [BUILD.md](BUILD.md) to build the app, run the tests, or prepare a release.
