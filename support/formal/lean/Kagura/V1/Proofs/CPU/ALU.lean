import Kagura.V1.CPU.ALU
import Kagura.V1.Proofs.CPU.Invalid
import Kagura.V1.Proofs.CPU.Common

namespace Kagura.V1.CPU

/-- `alu_add_spec` はADDの旧source値と符号拡張即値によるcommit式を示す。

[CPU仕様 §7「算術命令」](../../../../../../../specs/kagura/v1/cpu.md#7-算術命令) -/
theorem alu_add_spec {β : Type} (fields : Instruction) (state : ExecState) (bus : β) :
    aluExec .add fields state bus =
      commitWrite state (sequentialPC state.val.pc) fields.destination
        (sourceSum state.val.registers fields.source1 fields.source2 fields.immediate) bus := rfl

/-- `alu_mul_spec` はMULが旧source値の積を32 bitへ折り返す式を示す。

[CPU仕様 §7「算術命令」](../../../../../../../specs/kagura/v1/cpu.md#7-算術命令) -/
theorem alu_mul_spec {β : Type} (fields : Instruction) (state : ExecState) (bus : β) :
    aluExec .mul fields state bus =
      commitWrite state (sequentialPC state.val.pc) fields.destination
        (low32 ((state.val.registers.read fields.source1).val *
          (state.val.registers.read fields.source2).val : Nat)) bus := rfl

/-- `bit_one` は1-bit抽出がNatのtestBitと一致することを示す。

[CPU仕様 §7「算術命令」](../../../../../../../specs/kagura/v1/cpu.md#7-算術命令) -/
private theorem bit_one (x : W 32) (k : Nat) (hk : k < 32) :
    bit x k hk = 1 ↔ x.val.testBit k = true := by
  simp [bit, bits, Nat.testBit_eq_decide_div_mod_eq]

/-- `nand32_bit` は各出力bitが入力bitのNANDであることを示す。

[CPU仕様 §7「算術命令」](../../../../../../../specs/kagura/v1/cpu.md#7-算術命令) -/
theorem nand32_bit (x y : W 32) (k : Nat) (hk : k < 32) :
    bit (nand32 x y) k hk =
      if bit x k hk = 1 ∧ bit y k hk = 1 then 0 else 1 := by
  have h : bit (nand32 x y) k hk = 1 ↔ ¬(bit x k hk = 1 ∧ bit y k hk = 1) := by
    rw [bit_one, bit_one x, bit_one y]
    change (~~~(BitVec.ofFin x &&& BitVec.ofFin y)).getLsbD k = true ↔ _
    cases hbit : x.val.testBit k <;> simp [hk, hbit]
  have hb : bit (nand32 x y) k hk < 2 := by
    simp only [bit, bits, Nat.sub_self]
    exact Nat.mod_lt _ (by decide)
  split <;> omega

/-- `cmp_modes` はCMPの6つの有効modeと反転指定を一様に表す。

[CPU仕様 §8「比較命令」](../../../../../../../specs/kagura/v1/cpu.md#8-比較命令) -/
theorem cmp_modes (x y : W 32) :
    cmpValue x y 0 = (if x = y then 1 else 0) ∧
    cmpValue x y 1 = (if signed32 x < signed32 y then 1 else 0) ∧
    cmpValue x y 2 = (if x.val < y.val then 1 else 0) ∧
    cmpValue x y 4 = (if x = y then 0 else 1) ∧
    cmpValue x y 5 = (if signed32 x < signed32 y then 0 else 1) ∧
    cmpValue x y 6 = (if x.val < y.val then 0 else 1) := by
  have h4 : ((4 : W 16).val / 4 % 2 == 1) = true := rfl
  have h5 : ((5 : W 16).val / 4 % 2 == 1) = true := rfl
  have h6 : ((6 : W 16).val / 4 % 2 == 1) = true := rfl
  simp +decide [cmpValue, bits, Fin.ext_iff, h4, h5, h6]
  constructor <;> split <;> split <;> first | rfl | omega

/-- `shift_modes` は有効即値に対する左・論理右・算術右shiftの式を示す。

[CPU仕様 §9「SHIFT命令」](../../../../../../../specs/kagura/v1/cpu.md#9-shift命令) -/
theorem shift_modes (x y : W 32) (i : W 16) (valid : invalidShiftImmediate i = false) :
    let n := (y.val + i.val % 32) % 32
    (i.val / 16384 = 0 ∧ shiftValue x y i = low32 ((x.val : Int) * 2 ^ n)) ∨
    (i.val / 16384 = 2 ∧ (shiftValue x y i).val = x.val / 2 ^ n) ∨
    (i.val / 16384 = 3 ∧ shiftValue x y i = low32 (signed32 x / 2 ^ n)) := by
  have hi := i.isLt
  have good := (validShiftImmediate_iff i).mp valid
  have modes : i.val / 16384 = 0 ∨ i.val / 16384 = 2 ∨ i.val / 16384 = 3 := by omega
  rcases modes with h | h | h <;> simp [shiftValue, bits, h]

/-- 論理右shiftでは第k bitに元の第n+k bitを移し、空いた上位bitを0で埋める。

[CPU仕様 §9「SHIFT命令」](../../../../../../../specs/kagura/v1/cpu.md#9-shift命令) -/
theorem shift_logical_right_bit (x y : W 32) (i : W 16)
    (valid : invalidShiftImmediate i = false) (mode : i.val / 16384 = 2)
    (k : Nat) :
    let n := (y.val + i.val % 32) % 32
    (BitVec.ofFin (shiftValue x y i)).getLsbD k =
      if n + k < 32 then (BitVec.ofFin x).getLsbD (n + k) else false := by
  let n := (y.val + i.val % 32) % 32
  have he : BitVec.ofFin (shiftValue x y i) = (BitVec.ofFin x) >>> n := by
    rcases shift_modes x y i valid with ⟨h, _⟩ | ⟨_, h⟩ | ⟨h, _⟩
    · omega
    · apply BitVec.eq_of_toNat_eq
      rw [BitVec.toNat_ushiftRight, Nat.shiftRight_eq_div_pow]
      exact h
    · omega
  rw [he, BitVec.getLsbD_ushiftRight]
  dsimp only [n]
  split
  · rfl
  · apply BitVec.getLsbD_of_ge
    omega

/-- 算術右shiftでは第k bitに元の第n+k bitを移し、空いた上位bitを符号bitで埋める。

[CPU仕様 §9「SHIFT命令」](../../../../../../../specs/kagura/v1/cpu.md#9-shift命令) -/
theorem shift_arithmetic_right_bit (x y : W 32) (i : W 16)
    (valid : invalidShiftImmediate i = false) (mode : i.val / 16384 = 3)
    (k : Nat) (hk : k < 32) :
    let n := (y.val + i.val % 32) % 32
    (BitVec.ofFin (shiftValue x y i)).getLsbD k =
      if n + k < 32 then (BitVec.ofFin x).getLsbD (n + k) else (BitVec.ofFin x).msb := by
  let n := (y.val + i.val % 32) % 32
  have hs : (BitVec.ofFin x).toInt = signed32 x := by
    rw [BitVec.toInt_eq_toNat_cond, signed32_spec]
    simp only [BitVec.toNat_ofFin]
    split <;> split <;> omega
  have he : BitVec.ofFin (shiftValue x y i) = (BitVec.ofFin x).sshiftRight n := by
    rcases shift_modes x y i valid with ⟨h, _⟩ | ⟨h, _⟩ | ⟨_, h⟩
    · omega
    · omega
    · apply BitVec.eq_of_toNat_eq
      rw [h, BitVec.toNat_sshiftRight_eq_toNat_emod, hs, Int.shiftRight_eq_div_pow]
      rfl
  rw [he, BitVec.getLsbD_sshiftRight]
  simp [hk, n]

/-- CMP equalityとinvertの組合せを、命令wordのvalidity込みで確認する。

[CPU仕様 §8「比較命令」](../../../../../../../specs/kagura/v1/cpu.md#8-比較命令) -/
example :
    cmpValue (7 : W 32) 7 0 = 1 ∧
    cmpValue (7 : W 32) 7 4 = 0 ∧
    invalid (0xD3120004 : W 32) = false := by
  decide

/-- 負の奇数の算術右shift、シフト量の32での折り返し、論理右shiftを確認する。

[CPU仕様 §9「SHIFT命令」](../../../../../../../specs/kagura/v1/cpu.md#9-shift命令) -/
example :
    shiftValue (0xFFFFFFFD : W 32) 0 0xC001 = 0xFFFFFFFE ∧
    shiftValue (1 : W 32) 33 0 = 2 ∧
    shiftValue (0x80000000 : W 32) 0 0x8001 = 0x40000000 := by
  decide

/-- 0xFFFFFFFFは符号付き比較で1より小さく、符号なし比較では1より大きい。

[CPU仕様 §8「比較命令」](../../../../../../../specs/kagura/v1/cpu.md#8-比較命令) -/
example :
    cmpValue (0xFFFFFFFF : W 32) 1 1 = 1 ∧
    cmpValue (0xFFFFFFFF : W 32) 1 2 = 0 := by
  decide

/-- MULは積の下位32 bitをcommitし、immediateの値にかかわらず同じ結果を返す。

[CPU仕様 §7「算術命令」](../../../../../../../specs/kagura/v1/cpu.md#7-算術命令) -/
example :
    let result := fun i =>
      match aluExec .mul ⟨.mul, 3, 1, 2, i⟩
        ⟨⟨0, writeRegister (writeRegister resetRegisters 1 0xFFFFFFFF) 2 2⟩, by decide⟩ () with
      | .run state _ => (state.registers.read 3).val
      | .stop .. => 0
    result 0 = 0xFFFFFFFE ∧ result 0xABCD = 0xFFFFFFFE := by
  decide

end Kagura.V1.CPU
