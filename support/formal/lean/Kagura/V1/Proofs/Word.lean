import Kagura.V1.Word

namespace Kagura.V1

variable {n : Nat}

/-! ## 抽出範囲の値域 -/

/-- 有効な範囲 `x[h:l]` は `x` を `2^l` で整数除算し、下位 `h-l+1` bitを取った値に等しい。

[共通記法「ビット列」](../../../../../../specs/kagura/v1/notation.md#2-ビット列) -/
theorem bits_spec (x : W n) (h l : Nat) (hv : l ≤ h ∧ h < n) :
    bits x h l hv = x.val / 2 ^ l % 2 ^ (h - l + 1) := rfl

/-- `l ≤ h < n` なら、取り出した `x[h:l]` は `2^(h-l+1)` 未満になる。

[共通記法「ビット列」](../../../../../../specs/kagura/v1/notation.md#2-ビット列) -/
theorem bits_lt (x : W n) (h l : Nat) (hv : l ≤ h ∧ h < n) :
    bits x h l hv < 2 ^ (h - l + 1) := by
  rw [bits_spec]
  exact Nat.mod_lt _ (Nat.pow_pos (by decide : 0 < (2 : Nat)))

/-- `k < n` なら、1ビットを取り出した `x[k]` は 2 未満になる。

[共通記法「ビット列」](../../../../../../specs/kagura/v1/notation.md#2-ビット列) -/
theorem bit_lt_two (x : W n) (k : Nat) (hk : k < n) :
    bit x k hk < 2 := by
  simpa [bit] using bits_lt x k k ⟨Nat.le_refl k, hk⟩

/-- `k < n` なら、`x[k]` は 0 または 1 になる。

[共通記法「ビット列」](../../../../../../specs/kagura/v1/notation.md#2-ビット列) -/
theorem bit_zero_or_one (x : W n) (k : Nat) (hk : k < n) :
    bit x k hk = 0 ∨ bit x k hk = 1 := by
  have := bit_lt_two x k hk
  omega

/-- すべての bit が等しい2値は同じ幅の値である。

[共通記法「ビット列」](../../../../../../specs/kagura/v1/notation.md#2-ビット列) -/
theorem bit_ext {x y : W n}
    (h : ∀ j : Fin n, bit x j.val j.isLt = bit y j.val j.isLt) : x = y := by
  apply Fin.ext
  apply Nat.eq_of_testBit_eq
  intro i
  by_cases hi : i < n
  · have e : x.val / 2 ^ i % 2 = y.val / 2 ^ i % 2 := by
      simpa [bit, bits] using h ⟨i, hi⟩
    simp only [Nat.testBit_eq_decide_div_mod_eq, e]
  · have hn := Nat.pow_le_pow_right (by decide : 0 < (2 : Nat))
      (Nat.le_of_not_gt hi)
    rw [Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le x.isLt hn),
      Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le y.isLt hn)]

/-- 任意の有限 Boolean bit 列を表す幅 `n` の値がただ1つ存在する。

[共通記法「ビット列」](../../../../../../specs/kagura/v1/notation.md#2-ビット列) -/
theorem bit_sequence_exists_unique (f : Fin n → Bool) :
    ∃ x : W n,
      (∀ j : Fin n, bit x j.val j.isLt = (f j).toNat) ∧
        ∀ y : W n, (∀ j : Fin n, bit y j.val j.isLt = (f j).toNat) → y = x := by
  let v := BitVec.ofBoolListLE (List.ofFn f)
  let x : W n := ⟨v.toNat, by simpa [v] using v.isLt⟩
  have hx (j : Fin n) : bit x j.val j.isLt = (f j).toNat := by
    have hb : v.toNat.testBit j.val = f j := by
      change v.getLsbD j.val = f j
      unfold v
      rw [BitVec.getLsbD_ofBoolListLE]
      simp [List.getD, j.isLt]
    rw [Nat.testBit_eq_decide_div_mod_eq] at hb
    simp [bit, bits, x, ← hb, Bool.toNat]
    split <;> omega
  exact ⟨x, hx, fun y hy => bit_ext (fun j => (hy j).trans (hx j).symm)⟩

/-! ## 全幅の抽出と計算例 -/

/-- `n > 0` なら、全ビットを取り出した `x[n-1:0]` は元の値に等しい。

[共通記法「ビット列」](../../../../../../specs/kagura/v1/notation.md#2-ビット列) -/
theorem bits_full (x : W n) (hn : 0 < n) :
    bits x (n - 1) 0 ⟨Nat.zero_le _, by omega⟩ = x.val := by
  have he : n - 1 + 1 = n := by omega
  simp [bits, he, Nat.mod_eq_of_lt x.isLt]

-- [共通記法「ビット列」](../../../../../../specs/kagura/v1/notation.md#2-ビット列) の例では `10110110₂` の bit 5 から 2 が `1101₂` になる。
example : bits (0b10110110 : W 8) 5 2 (by decide) = 0b1101 := by
  decide

end Kagura.V1
