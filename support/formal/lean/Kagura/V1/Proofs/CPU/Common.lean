import Kagura.V1.CPU.Common

namespace Kagura.V1.CPU

/-- `sext16` は仕様の2つの場合分けに一致する。

[共通関数](../../../../../../../specs/kagura/v1/cpu.md#3-共通関数) -/
theorem sext16_spec (i : W 16) :
    sext16 i = if i.val < 2 ^ 15 then (i.val : Int) else (i.val : Int) - 2 ^ 16 := rfl

/-- `sext16` の結果は16-bit符号付き整数の範囲にある。

[共通関数](../../../../../../../specs/kagura/v1/cpu.md#3-共通関数) -/
theorem sext16_range (i : W 16) : -(2 ^ 15 : Int) ≤ sext16 i ∧ sext16 i < 2 ^ 15 := by
  unfold sext16
  split <;> omega

/-- `low32` は入力整数を2^32で割ったユークリッド剰余を返す。

[共通関数](../../../../../../../specs/kagura/v1/cpu.md#3-共通関数) -/
theorem low32_spec (x : Int) : ((low32 x).val : Int) = x % (2 ^ 32 : Int) := by
  exact Int.toNat_of_nonneg (Int.emod_nonneg x (by decide : (2 ^ 32 : Int) ≠ 0))

/-- `signed32` は仕様の2つの場合分けに一致する。

[共通関数](../../../../../../../specs/kagura/v1/cpu.md#3-共通関数) -/
theorem signed32_spec (x : W 32) :
    signed32 x = if x.val < 2 ^ 31 then (x.val : Int) else (x.val : Int) - 2 ^ 32 := rfl

/-- `signed32` の結果は32-bit符号付き整数の範囲にある。

[共通関数](../../../../../../../specs/kagura/v1/cpu.md#3-共通関数) -/
theorem signed32_range (x : W 32) : -(2 ^ 31 : Int) ≤ signed32 x ∧ signed32 x < 2 ^ 31 := by
  unfold signed32
  split <;> omega

/-- `sourceSum` は命令開始時のregister状態から2つのsource selectorが指す値を読む。

[共通関数](../../../../../../../specs/kagura/v1/cpu.md#3-共通関数) -/
theorem sourceSum_spec (registers : RegisterFile) (s1 s2 : W 4) (i : W 16) :
    sourceSum registers s1 s2 i =
      low32 (((registers.read s1).val : Int) + ((registers.read s2).val : Int) + sext16 i) := rfl

/-- 最初の加算を先に折り返しても全体の32-bit結果は変わらない。

[共通関数](../../../../../../../specs/kagura/v1/cpu.md#3-共通関数) -/
theorem low32_add_left (x y : Int) : low32 (((low32 x).val : Int) + y) = low32 (x + y) := by
  apply Fin.ext
  apply Int.ofNat_inj.mp
  rw [low32_spec, low32_spec, low32_spec, Int.emod_add_emod]

/-- `sourceSum` を段階的に加算して折り返しても同じ値になる。

[共通関数](../../../../../../../specs/kagura/v1/cpu.md#3-共通関数) -/
theorem sourceSum_intermediate_wrap (registers : RegisterFile) (s1 s2 : W 4) (i : W 16) :
    sourceSum registers s1 s2 i =
      low32 (((low32 (((registers.read s1).val : Int) + ((registers.read s2).val : Int))).val : Int) + sext16 i) := by
  rw [sourceSum_spec, low32_add_left]

/-- 符号付きに読んだ値を32-bitへ戻すと元のwordになる。

[共通関数](../../../../../../../specs/kagura/v1/cpu.md#3-共通関数) -/
theorem low32_signed32 (x : W 32) : low32 (signed32 x) = x := by
  apply Fin.ext
  apply Int.ofNat_inj.mp
  rw [low32_spec]
  unfold signed32
  split <;> omega

/-- 32-bit符号付き範囲の整数は折り返し後も同じ符号付き値になる。

[共通関数](../../../../../../../specs/kagura/v1/cpu.md#3-共通関数) -/
theorem signed32_low32 (z : Int) (hz : -(2 ^ 31 : Int) ≤ z ∧ z < 2 ^ 31) :
    signed32 (low32 z) = z := by
  have h := low32_spec z
  unfold signed32
  split <;> omega

/-- 16-bit即値の符号拡張は32-bit折り返しと符号付き読みに保たれる。

[共通関数](../../../../../../../specs/kagura/v1/cpu.md#3-共通関数) -/
theorem signed32_low32_sext16 (i : W 16) : signed32 (low32 (sext16 i)) = sext16 i := by
  apply signed32_low32
  have h := sext16_range i
  omega

/-! ## 計算例 -/

-- [共通関数](../../../../../../../specs/kagura/v1/cpu.md#3-共通関数) の16-bit符号境界。
example : sext16 (0x7FFF : W 16) = 32767 := by decide
example : sext16 (0x8000 : W 16) = -32768 := by decide
example : sext16 (0xFFFF : W 16) = -1 := by decide

-- [共通関数](../../../../../../../specs/kagura/v1/cpu.md#3-共通関数) の32-bit符号境界。
example : signed32 (0x7FFFFFFF : W 32) = 2147483647 := by decide
example : signed32 (0x80000000 : W 32) = -2147483648 := by decide
example : signed32 (0xFFFFFFFF : W 32) = -1 := by decide

-- [共通関数](../../../../../../../specs/kagura/v1/cpu.md#3-共通関数) の負値と大きな整数の折り返し。
example : low32 (-1) = 0xFFFFFFFF := by decide
example : low32 (2 ^ 32 + 5) = 5 := by decide
example : low32 (-(2 ^ 32) - 7) = 0xFFFFFFF9 := by decide

-- [add/wrap-three](../../../../../../../specs/kagura/v1/conformance/cases/cpu/add/wrap-three/case.toml)
example : sourceSum (writeRegister (writeRegister resetRegisters 1 0xFFFFFFFE) 2 2) 1 2 1 = 1 := by decide

-- [add/overlap-all](../../../../../../../specs/kagura/v1/conformance/cases/cpu/add/overlap-all/case.toml)
example : sourceSum (writeRegister resetRegisters 1 4) 1 1 1 = 9 := by decide

-- [add/imm-min-neg](../../../../../../../specs/kagura/v1/conformance/cases/cpu/add/imm-min-neg/case.toml)
example : sourceSum (writeRegister resetRegisters 1 0x10000) 1 2 0x8000 = 0x8000 := by decide

end Kagura.V1.CPU
