import Foundation

/// Writes a search as a self-contained Lean 4 file, so its claims can be checked without trusting this app.
/// The file uses only Lean's built-in library. Anything the app cannot prove appears as a named assumption.
struct LeanExport {
    /// Checking time climbs steeply with this count. At 400, Lean needs roughly 20 seconds.
    static let maximumNumbers = 400
    static let testedVersion = "4.34.1"

    enum ExportError: LocalizedError {
        case tooManyNumbers

        var errorDescription: String? {
            "This search uses more than \(LeanExport.maximumNumbers.formatted()) allowed numbers, which is too many for Lean to check in reasonable time. Use fewer primes or a lower cutoff."
        }
    }

    /// How much of the claim the file proves.
    enum Claim: Equatable {
        /// Complete at any size, with no assumption.
        case complete
        /// Complete at any size if a stated bound holds.
        case assuming(String)
        /// Complete only up to the cutoff.
        case searchedRange
    }

    let claim: Claim
    let text: String

    init(_ result: SearchResult) throws {
        let primes = result.parameters.primes

        if case .complete = result.coverage, !primes.contains(2) {
            claim = .complete
            text = Self.file(primes: primes, claim: claim, sections: [Self.oddPrimes], theorems: ["no_solutions"])
            return
        }

        let limit: Int
        switch result.coverage {
        case .complete(let bound):
            if case .published = bound.source {
                claim = .assuming("The bound comes from the published classification by \(StoppingBound.authors):\n\(StoppingBound.paperURL)")
                limit = bound.cutoff
            } else {
                claim = .complete
                // The Lean rule allows totals up to q + 1, or 9 when q = 3.
                limit = primes == [2] ? 2 : primes[1] == 3 ? 9 : primes[1] + 1
            }
        case .conditional(let bound):
            claim = .assuming("It would follow from c < rad(abc)² for every coprime a + b = c. That bound is unproven.")
            limit = bound.cutoff
        case .bounded, .belowStoppingCutoff, .boundMismatch:
            claim = .searchedRange
            limit = result.parameters.cutoff
        }

        let ending: String
        let theorem: String
        switch claim {
        case .complete:
            ending = primes == [2] ? Self.onlyTwo : Self.twoPrimes(oddPrime: primes[1])
            theorem = "complete"
        case .assuming(let source):
            ending = Self.assumed(source: source)
            theorem = "complete_if_bounded"
        case .searchedRange:
            ending = ""
            theorem = "complete_up_to_limit"
        }

        // The cutoff may differ from the one searched, because the file needs only the proven range.
        let parameters = SearchParameters(primes: primes, cutoff: limit)
        guard let numbers = try IntegerSearch.allowedIntegers(parameters, maximum: Self.maximumNumbers) else {
            throw ExportError.tooManyNumbers
        }
        let solutions = try IntegerSearch.run(parameters).solutions
        text = Self.file(
            primes: primes, claim: claim,
            sections: [Self.search(limit: limit, numbers: Self.list(numbers.map(String.init)),
                                   solutions: Self.list(solutions.map { "(\($0.a), \($0.b), \($0.c))" }),
                                   multiple: Self.multiple(primes: primes, limit: limit)), ending],
            theorems: ["listed_are_solutions", theorem])
    }

    private static func file(primes: [Int], claim: Claim, sections: [String], theorems: [String]) -> String {
        let summary = switch claim {
        case .complete: "This file proves the full list of solutions, however large, with no extra assumption."
        case .assuming: "This file proves the full list of solutions IF the assumption named `bound` is true.\nThe assumption itself is not proved here."
        case .searchedRange: "This file proves the list of solutions up to its limit. It says nothing about larger totals."
        }
        let header = """
        /-
        Solutions of a + b = c using only the primes \(primes.map(String.init).joined(separator: ", "))
        Exported from MathProofBound

        \(summary)

        Here a, b, and c are positive, a ≤ b, and a and b share no prime factor.
        To check it, run `lean` on this file. It needs Lean 4 and no other library. Tested with Lean \(testedVersion).
        No errors means every proof was accepted. The last lines list the axioms used. Only propext,
        Quot.sound, and Classical.choice should appear, which are Lean's standard ones.
        -/
        """
        let axioms = theorems.map { "#print axioms \($0)" }.joined(separator: "\n")
        return ([header, statement(primes: list(primes.map(String.init)))] + sections.filter { !$0.isEmpty } + [axioms])
            .joined(separator: "\n\n") + "\n"
    }

    /// A number every allowed integer up to the limit divides.
    private static func multiple(primes: [Int], limit: Int) -> String {
        let exponent = max(1, Int.bitWidth - 1 - limit.leadingZeroBitCount)
        return "(\(primes.map(String.init).joined(separator: " * "))) ^ \(exponent)"
    }

    private static func list(_ items: [String]) -> String {
        var lines = [""]
        for (index, item) in items.enumerated() {
            let piece = item + (index + 1 < items.count ? ", " : "")
            if lines[lines.count - 1].count + piece.count > 92 { lines.append("") }
            lines[lines.count - 1] += piece
        }
        return "[" + lines.map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: "\n  ") + "]"
    }

    // MARK: Lean source

    private static func statement(primes: String) -> String {
        #"""
        def primes : List Nat := \#(primes)

        /-- Numbers made by multiplying allowed primes together, starting from 1. -/
        inductive Built : Nat → Prop
          | one : Built 1
          | mul {p n : Nat} : p ∈ primes → Built n → Built (p * n)

        /-- A solution of a + b = c, listed once with a ≤ b, using only allowed primes. -/
        structure IsSolution (a b c : Nat) : Prop where
          le : a ≤ b
          sum : a + b = c
          coprime : Nat.gcd a b = 1
          builtA : Built a
          builtB : Built b
          builtC : Built c
        """#
    }

    private static func search(limit: Int, numbers: String, solutions: String, multiple: String) -> String {
        #"""
        /-- Every total up to this number is checked in this file. -/
        def limit : Nat := \#(limit)

        /-- Every allowed number up to the limit. Lean checks below that none is missing. -/
        def numbers : List Nat := \#(numbers)

        def solutions : List (Nat × Nat × Nat) := \#(solutions)

        /-- Every number in `numbers` divides this one, which gives a fast test. -/
        def multiple : Nat := \#(multiple)

        theorem primes_pos : ∀ p ∈ primes, 0 < p := by decide +kernel

        theorem numbers_closed : (numbers.all fun n => primes.all fun p =>
            Nat.blt limit (p * n) || numbers.contains (p * n)) = true := by decide +kernel

        theorem numbers_reduce : (numbers.all fun n => n == 1 || primes.any fun p =>
            n % p == 0 && Nat.blt (n / p) n && numbers.contains (n / p)) = true := by decide +kernel

        theorem numbers_divide : (numbers.all fun n => multiple % n == 0) = true := by decide +kernel

        theorem pairs_checked : (numbers.all fun a => numbers.all fun b =>
            !(Nat.ble a b && Nat.ble (a + b) limit && Nat.beq (multiple % (a + b)) 0
              && Nat.beq (Nat.gcd a b) 1) || solutions.contains (a, b, a + b)) = true := by decide +kernel

        theorem solutions_checked : (solutions.all fun t =>
            Nat.ble t.1 t.2.1 && t.1 + t.2.1 == t.2.2 && Nat.gcd t.1 t.2.1 == 1
              && numbers.contains t.1 && numbers.contains t.2.1 && numbers.contains t.2.2) = true := by
          decide +kernel

        theorem built_pos {n : Nat} (h : Built n) : 0 < n := by
          induction h with
          | one => decide
          | mul hp _ ih => exact Nat.mul_pos (primes_pos _ hp) ih

        theorem mem_numbers {n : Nat} (h : Built n) : n ≤ limit → n ∈ numbers := by
          induction h with
          | one => intro _; decide +kernel
          | @mul p n hp _ ih =>
            intro hle
            have hn : n ≤ limit := Nat.le_trans (Nat.le_mul_of_pos_left n (primes_pos p hp)) hle
            have h := List.all_eq_true.mp (List.all_eq_true.mp numbers_closed n (ih hn)) p hp
            rcases Bool.or_eq_true _ _ |>.mp h with h | h
            · exact absurd hle (Nat.not_le.mpr (Nat.blt_eq.mp h))
            · exact List.contains_iff_mem.mp h

        theorem built_of_mem (n : Nat) : n ∈ numbers → Built n := by
          induction n using Nat.strongRecOn with
          | _ n ih =>
            intro hn
            have h := List.all_eq_true.mp numbers_reduce n hn
            rcases Bool.or_eq_true _ _ |>.mp h with h | h
            · rw [eq_of_beq h]; exact Built.one
            · obtain ⟨p, hp, h⟩ := List.any_eq_true.mp h
              simp only [Bool.and_eq_true, beq_iff_eq] at h
              have hb := ih (n / p) (Nat.blt_eq.mp h.1.2) (List.contains_iff_mem.mp h.2)
              have hm := Built.mul hp hb
              rwa [Nat.mul_div_cancel' (Nat.dvd_of_mod_eq_zero h.1.1)] at hm

        /-- Everything on the list really is a solution. -/
        theorem listed_are_solutions : ∀ t ∈ solutions, IsSolution t.1 t.2.1 t.2.2 := by
          intro t ht
          have h := List.all_eq_true.mp solutions_checked t ht
          simp only [Bool.and_eq_true, beq_iff_eq] at h
          obtain ⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩ := h
          exact ⟨Nat.le_of_ble_eq_true h1, h2, h3, built_of_mem _ (List.contains_iff_mem.mp h4),
            built_of_mem _ (List.contains_iff_mem.mp h5), built_of_mem _ (List.contains_iff_mem.mp h6)⟩

        /-- No solution with a total up to the limit is missing from the list. -/
        theorem complete_up_to_limit {a b c : Nat} (h : IsSolution a b c) (hc : c ≤ limit) :
            (a, b, c) ∈ solutions := by
          obtain ⟨hle, rfl, hg, ha, hb, hs⟩ := h
          have ha' := mem_numbers ha (Nat.le_trans (Nat.le_add_right a b) hc)
          have hb' := mem_numbers hb (Nat.le_trans (Nat.le_add_left b a) hc)
          have hd := List.all_eq_true.mp numbers_divide _ (mem_numbers hs hc)
          have h := List.all_eq_true.mp (List.all_eq_true.mp pairs_checked a ha') b hb'
          have ht : (Nat.ble a b && Nat.ble (a + b) limit && Nat.beq (multiple % (a + b)) 0
              && Nat.beq (Nat.gcd a b) 1) = true := by
            simp only [Bool.and_eq_true]
            exact ⟨⟨⟨Nat.ble_eq.mpr hle, Nat.ble_eq.mpr hc⟩, by rw [eq_of_beq hd]; rfl⟩, by rw [hg]; rfl⟩
          rw [ht] at h
          exact List.contains_iff_mem.mp (by simpa using h)
        """#
    }

    private static func assumed(source: String) -> String {
        #"""
        /-- ASSUMPTION: `bound` is not proved in this file. It says no solution has a total above the limit.
        \#(source)
        If the assumption is true, the list above is complete. -/
        theorem complete_if_bounded (bound : ∀ a b c, IsSolution a b c → c ≤ limit)
            {a b c : Nat} (h : IsSolution a b c) : (a, b, c) ∈ solutions :=
          complete_up_to_limit h (bound a b c h)
        """#
    }

    private static let oddPrimes = #"""
        theorem primes_odd : ∀ p ∈ primes, p % 2 = 1 := by decide

        theorem built_odd {n : Nat} (h : Built n) : n % 2 = 1 := by
          induction h with
          | one => rfl
          | mul hp _ ih => rw [Nat.mul_mod, primes_odd _ hp, ih]

        /-- Odd plus odd is even, so these primes have no solutions at any size. -/
        theorem no_solutions (a b c : Nat) : ¬ IsSolution a b c := by
          intro h
          have := built_odd h.builtA
          have := built_odd h.builtB
          have := built_odd h.builtC
          have := h.sum
          omega
        """#

    private static let onlyTwo = #"""
        theorem built_even_or_one {n : Nat} (h : Built n) : n = 1 ∨ n % 2 = 0 := by
          induction h with
          | one => exact Or.inl rfl
          | mul hp _ _ => right; rw [List.mem_singleton.mp hp]; exact Nat.mul_mod_right 2 _

        /-- The stopping rule: with 2 as the only allowed prime, the total is always 2. -/
        theorem stopping_rule {a b c : Nat} (h : IsSolution a b c) : c ≤ limit := by
          obtain ⟨hle, rfl, hg, ha, hb, hc⟩ := h
          have a0 := built_pos ha
          have hl : 2 ≤ limit := by decide
          have hn : ¬ (a % 2 = 0 ∧ b % 2 = 0) := by
            intro ⟨h1, h2⟩
            have := Nat.dvd_gcd (Nat.dvd_of_mod_eq_zero h1) (Nat.dvd_of_mod_eq_zero h2)
            rw [hg] at this
            have := Nat.dvd_one.mp this
            omega
          have := built_even_or_one ha
          have := built_even_or_one hb
          have := built_even_or_one hc
          omega

        /-- The list is complete: this is the only solution. -/
        theorem complete {a b c : Nat} (h : IsSolution a b c) : (a, b, c) ∈ solutions :=
          complete_up_to_limit h (stopping_rule h)
        """#

    private static func twoPrimes(oddPrime: Int) -> String {
        #"""
        set_option linter.unusedSimpArgs false

        theorem odd_dvd_two_pow {s m : Nat} (hs : s % 2 = 1) (h : s ∣ 2 ^ m) : s = 1 := by
          induction m with
          | zero => exact Nat.dvd_one.mp h
          | succ m ih =>
            have hc : Nat.Coprime s 2 := by
              show Nat.gcd s 2 = 1
              rw [Nat.gcd_comm, Nat.gcd_rec, hs]
              rfl
            exact ih (hc.dvd_of_dvd_mul_right (by rwa [Nat.pow_succ] at h))

        theorem pow_mod_two {x : Nat} (hx : x % 2 = 1) (n : Nat) : x ^ n % 2 = 1 := by
          induction n with
          | zero => rfl
          | succ n ih => rw [Nat.pow_succ, Nat.mul_mod, ih, hx]

        /-- x + 1 divides x ^ n + 1 for odd n, and the other factor is odd. -/
        theorem plus_factor (x : Nat) (hx : x % 2 = 1) (k : Nat) :
            ∃ s, s % 2 = 1 ∧ x ^ (2 * k + 1) + 1 = (x + 1) * s := by
          obtain ⟨r, rfl⟩ : ∃ r, x = r + 1 := ⟨x - 1, by omega⟩
          induction k with
          | zero => exact ⟨1, rfl, by simp⟩
          | succ k ih =>
            obtain ⟨s, hs, h⟩ := ih
            have hpos : 0 < s := by omega
            obtain ⟨t, rfl⟩ : ∃ t, s = t + 1 := ⟨s - 1, by omega⟩
            refine ⟨(r + 1) * (r + 1) * t + (r * r + r + 1), ?_, ?_⟩
            · obtain ⟨u, rfl⟩ : ∃ u, r = 2 * u := ⟨r / 2, by omega⟩
              obtain ⟨v, rfl⟩ : ∃ v, t = 2 * v := ⟨t / 2, by omega⟩
              have e : (2 * u + 1) * (2 * u + 1) * (2 * v) + (2 * u * (2 * u) + 2 * u + 1)
                  = 2 * ((2 * u + 1) * (2 * u + 1) * v + (u * (2 * u) + u)) + 1 := by
                simp only [Nat.mul_add, Nat.add_mul, Nat.mul_assoc, Nat.mul_left_comm, Nat.mul_comm]; omega
              rw [e]; omega
            · have e : (r + 1) ^ (2 * (k + 1) + 1) = (r + 1) * (r + 1) * (r + 1) ^ (2 * k + 1) := by
                rw [show 2 * (k + 1) + 1 = (2 * k + 1) + 1 + 1 by omega, Nat.pow_succ, Nat.pow_succ]
                simp only [Nat.mul_assoc, Nat.mul_comm, Nat.mul_left_comm]
              have h2 := congrArg (fun z => (r + 1) * (r + 1) * z) h
              simp only [Nat.mul_add, Nat.mul_one] at h2
              rw [e]
              generalize (r + 1) ^ (2 * k + 1) = y at *
              simp only [Nat.mul_add, Nat.add_mul, Nat.mul_one, Nat.one_mul, Nat.mul_assoc,
                Nat.mul_left_comm, Nat.mul_comm] at h2 ⊢
              omega

        /-- r divides (r + 1) ^ n - 1 for odd n, and the other factor is odd when r is even. -/
        theorem minus_factor (r : Nat) (hr : r % 2 = 0) (k : Nat) :
            ∃ s, s % 2 = 1 ∧ (r + 1) ^ (2 * k + 1) = r * s + 1 := by
          induction k with
          | zero => exact ⟨1, rfl, by simp⟩
          | succ k ih =>
            obtain ⟨s, hs, h⟩ := ih
            refine ⟨(r + 1) * (r + 1) * s + (r + 2), ?_, ?_⟩
            · have h1 : (r + 1) * (r + 1) * s % 2 = 1 := by
                rw [Nat.mul_mod, Nat.mul_mod (r + 1), show (r + 1) % 2 = 1 by omega, hs]
              omega
            · rw [show 2 * (k + 1) + 1 = (2 * k + 1) + 1 + 1 by omega, Nat.pow_succ, Nat.pow_succ, h]
              simp only [Nat.mul_add, Nat.add_mul, Nat.mul_one, Nat.one_mul, Nat.mul_assoc,
                Nat.mul_left_comm, Nat.mul_comm]
              omega

        theorem plus_case {x n m : Nat} (hx : x % 2 = 1) (h : 1 + x ^ n = 2 ^ m) : 2 ^ m ≤ x + 1 := by
          rcases Nat.mod_two_eq_zero_or_one n with hn | hn
          · obtain ⟨k, rfl⟩ : ∃ k, n = k * 2 := ⟨n / 2, by omega⟩
            have h4 : x ^ (k * 2) % 4 = 1 := by
              rw [Nat.pow_mul, Nat.pow_two, Nat.mul_mod]
              have := pow_mod_two hx k
              have : x ^ k % 4 = 1 ∨ x ^ k % 4 = 3 := by omega
              rcases this with h | h <;> rw [h]
            match m with
            | 0 => simp
            | 1 => omega
            | m + 2 =>
              have : 2 ^ (m + 2) = 4 * 2 ^ m := by rw [Nat.pow_succ, Nat.pow_succ]; omega
              omega
          · obtain ⟨k, rfl⟩ : ∃ k, n = 2 * k + 1 := ⟨n / 2, by omega⟩
            obtain ⟨s, hs, e⟩ := plus_factor x hx k
            have hm : (x + 1) * s = 2 ^ m := by omega
            have : s = 1 := odd_dvd_two_pow hs ⟨x + 1, by rw [← hm, Nat.mul_comm]⟩
            subst this
            omega

        theorem minus_case {x n m : Nat} (hx : x % 2 = 1) (h3 : 3 ≤ x) (h : 1 + 2 ^ m = x ^ n) :
            x ^ n ≤ x ∨ (x = 3 ∧ x ^ n = 9) := by
          have hpow : 0 < 2 ^ m := Nat.two_pow_pos m
          rcases Nat.mod_two_eq_zero_or_one n with hn | hn
          · obtain ⟨k, rfl⟩ : ∃ k, n = k * 2 := ⟨n / 2, by omega⟩
            right
            have ho := pow_mod_two hx k
            have hk : k ≠ 0 := by rintro rfl; simp at h
            have hxk : x ≤ x ^ k := by
              calc x = x ^ 1 := (Nat.pow_one x).symm
                _ ≤ x ^ k := Nat.pow_le_pow_right (by omega) (by omega)
            rw [Nat.pow_mul, Nat.pow_two] at h ⊢
            generalize x ^ k = y at *
            obtain ⟨z, rfl⟩ : ∃ z, y = 2 * z + 1 := ⟨y / 2, by omega⟩
            have e : 2 ^ m = 4 * (z * (z + 1)) := by
              have e1 : 2 * z * (2 * z) = 4 * (z * z) := Nat.mul_mul_mul_comm 2 z 2 z
              simp only [Nat.mul_add, Nat.add_mul, Nat.mul_one, Nat.one_mul, e1] at h ⊢
              omega
            have hz : z = 1 := by
              rcases Nat.mod_two_eq_zero_or_one z with h0 | h1
              · have : z + 1 = 1 := odd_dvd_two_pow (m := m) (by omega)
                  ⟨4 * z, by rw [e, Nat.mul_comm (z + 1), Nat.mul_assoc]⟩
                omega
              · exact odd_dvd_two_pow (m := m) h1
                  ⟨4 * (z + 1), by rw [e, Nat.mul_left_comm]⟩
            subst hz
            omega
          · obtain ⟨k, rfl⟩ : ∃ k, n = 2 * k + 1 := ⟨n / 2, by omega⟩
            left
            obtain ⟨r, rfl⟩ : ∃ r, x = r + 1 := ⟨x - 1, by omega⟩
            obtain ⟨s, hs, e⟩ := minus_factor r (by omega) k
            have hm : r * s = 2 ^ m := by omega
            have : s = 1 := odd_dvd_two_pow hs ⟨r, by rw [← hm, Nat.mul_comm]⟩
            subst this
            omega

        theorem minus_le {x y z : Nat} (h : x + 1 ≤ z ∧ (x = 3 → 9 ≤ z)) (hy : y ≤ x ∨ (x = 3 ∧ y = 9)) :
            y ≤ z := by omega

        /-- The odd allowed prime. -/
        def q : Nat := \#(oddPrime)

        theorem built_form {n : Nat} (h : Built n) : ∃ i j, n = 2 ^ i * q ^ j := by
          induction h with
          | one => exact ⟨0, 0, by simp⟩
          | mul hp _ ih =>
            obtain ⟨i, j, rfl⟩ := ih
            rcases List.mem_cons.mp hp with rfl | hp
            · exact ⟨i + 1, j, by rw [Nat.pow_succ]; simp only [Nat.mul_assoc, Nat.mul_comm, Nat.mul_left_comm]⟩
            · rw [List.mem_singleton.mp hp]
              exact ⟨i, j + 1, by
                rw [Nat.pow_succ]; show q * _ = _
                simp only [Nat.mul_assoc, Nat.mul_comm, Nat.mul_left_comm]⟩

        /-- A built number is 1, or has 2 or q as a factor. Without one of them it is a power of the other. -/
        theorem built_cases {n : Nat} (h : Built n) :
            (n = 1 ∨ 2 ∣ n ∨ q ∣ n) ∧ (¬ q ∣ n → ∃ i, n = 2 ^ i) ∧ (¬ 2 ∣ n → ∃ j, n = q ^ j) := by
          obtain ⟨i, j, rfl⟩ := built_form h
          have h2 : ∀ i, 2 ∣ 2 ^ (i + 1) * q ^ j := fun i =>
            ⟨2 ^ i * q ^ j, by rw [Nat.pow_succ, Nat.mul_comm (2 ^ i) 2, Nat.mul_assoc]⟩
          have hq : ∀ j, q ∣ 2 ^ i * q ^ (j + 1) := fun j =>
            ⟨2 ^ i * q ^ j, by rw [Nat.pow_succ, Nat.mul_comm (q ^ j) q, Nat.mul_left_comm]⟩
          refine ⟨?_, ?_, ?_⟩
          · match i, j with
            | 0, 0 => left; simp
            | i + 1, _ => right; left; exact h2 i
            | _, j + 1 => right; right; exact hq j
          · intro hn
            match j with
            | 0 => exact ⟨i, by simp⟩
            | j + 1 => exact absurd (hq j) hn
          · intro hn
            match i with
            | 0 => exact ⟨j, by simp⟩
            | i + 1 => exact absurd (h2 i) hn

        /-- The stopping rule: no solution for these primes has a total above the limit. -/
        theorem stopping_rule {a b c : Nat} (h : IsSolution a b c) : c ≤ limit := by
          obtain ⟨hle, rfl, hg, ha, hb, hc⟩ := h
          have hq2 : q % 2 = 1 := by decide
          have hq3 : 3 ≤ q := by decide
          have share : ∀ d, 1 < d → ¬ (d ∣ a ∧ d ∣ b) := by
            intro d hd ⟨h1, h2⟩
            have := Nat.dvd_gcd h1 h2
            rw [hg] at this
            have := Nat.dvd_one.mp this
            omega
          have shareA : ∀ d, 1 < d → ¬ (d ∣ a ∧ d ∣ a + b) := fun d hd ⟨h1, h2⟩ =>
            share d hd ⟨h1, (Nat.dvd_add_right h1).mp h2⟩
          have shareB : ∀ d, 1 < d → ¬ (d ∣ b ∧ d ∣ a + b) := fun d hd ⟨h1, h2⟩ =>
            share d hd ⟨(Nat.dvd_add_left h1).mp h2, h1⟩
          have h2 : 1 < 2 := by decide
          have hq1 : 1 < q := by omega
          obtain ⟨ca, _, _⟩ := built_cases ha
          obtain ⟨cb, b2, bq⟩ := built_cases hb
          obtain ⟨cc, c2, cq⟩ := built_cases hc
          have a0 := built_pos ha
          have hl : q + 1 ≤ limit ∧ (q = 3 → 9 ≤ limit) := by decide
          by_cases b1 : b = 1
          · omega
          rcases ca with rfl | ha2 | haq
          · rcases cb with h | hb2 | hbq
            · exact absurd h b1
            · have hc2 : ¬ 2 ∣ 1 + b := fun h => shareB 2 h2 ⟨hb2, h⟩
              rcases cc with h | h | hcq
              · omega
              · exact absurd h hc2
              · obtain ⟨m, hm⟩ := b2 fun h => shareB q hq1 ⟨h, hcq⟩
                obtain ⟨n, hn⟩ := cq hc2
                rw [hm] at hn ⊢
                rw [hn]
                exact minus_le hl (minus_case hq2 hq3 hn)
            · have hcq : ¬ q ∣ 1 + b := fun h => shareB q hq1 ⟨hbq, h⟩
              rcases cc with h | hc2 | h
              · omega
              · obtain ⟨n, hn⟩ := bq fun h => shareB 2 h2 ⟨h, hc2⟩
                obtain ⟨m, hm⟩ := c2 hcq
                rw [hn] at hm ⊢
                rw [hm]
                exact Nat.le_trans (plus_case hq2 hm) hl.1
              · exact absurd h hcq
          · rcases cb with h | h | hbq
            · exact absurd h b1
            · exact absurd ⟨ha2, h⟩ (share 2 h2)
            · rcases cc with h | h | h
              · omega
              · exact absurd ⟨ha2, h⟩ (shareA 2 h2)
              · exact absurd ⟨hbq, h⟩ (shareB q hq1)
          · rcases cb with h | hb2 | h
            · exact absurd h b1
            · rcases cc with h | h | h
              · omega
              · exact absurd ⟨hb2, h⟩ (shareB 2 h2)
              · exact absurd ⟨haq, h⟩ (shareA q hq1)
            · exact absurd ⟨haq, h⟩ (share q hq1)

        /-- The list is complete: these are all the solutions, however large. -/
        theorem complete {a b c : Nat} (h : IsSolution a b c) : (a, b, c) ∈ solutions :=
          complete_up_to_limit h (stopping_rule h)
        """#
    }
}
