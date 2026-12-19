import Kagura.V1.CPU.State

namespace Kagura.V1.CPU

/-! ## Reset と register update -/

/-- Reset は PC とすべての register を 0 にする。

[アーキテクチャ状態](../../../../../../../specs/kagura/v1/cpu.md#1-アーキテクチャ状態) -/
theorem resetState_values (k : W 4) :
    resetState.pc = 0 ∧ resetState.registers.read k = 0 := by
  exact ⟨rfl, rfl⟩

/-- Register update 後も `r0` は 0 を保つ。

[アーキテクチャ状態](../../../../../../../specs/kagura/v1/cpu.md#1-アーキテクチャ状態) -/
theorem writeRegister_r0_zero (registers : RegisterFile) (destination : W 4)
    (value : W 32) :
    (writeRegister registers destination value).read 0 = 0 :=
  (writeRegister registers destination value).r0_zero

/-- `r0` への書き込みは register file を変えない。

[アーキテクチャ状態](../../../../../../../specs/kagura/v1/cpu.md#1-アーキテクチャ状態) -/
theorem writeRegister_zero (registers : RegisterFile) (value : W 32) :
    writeRegister registers 0 value = registers := by
  simp [writeRegister]

/-- 非零の destination へ書いた値が読み戻せる。

[アーキテクチャ状態](../../../../../../../specs/kagura/v1/cpu.md#1-アーキテクチャ状態) -/
theorem writeRegister_destination (registers : RegisterFile) (destination : W 4)
    (value : W 32) (hd : destination ≠ 0) :
    (writeRegister registers destination value).read destination = value := by
  simp [writeRegister, hd]

/-- destination 以外の register は旧値を保つ。

[アーキテクチャ状態](../../../../../../../specs/kagura/v1/cpu.md#1-アーキテクチャ状態) -/
theorem writeRegister_other (registers : RegisterFile) (destination k : W 4)
    (value : W 32) (hk : k ≠ destination) :
    (writeRegister registers destination value).read k = registers.read k := by
  by_cases hd : destination = 0
  · simp [writeRegister, hd]
  · simp [writeRegister, hd, hk]

/-- `writeRegister` の各register値は仕様の `U(R,d,x)(k)` と一致する。

[アーキテクチャ状態](../../../../../../../specs/kagura/v1/cpu.md#1-アーキテクチャ状態) -/
theorem writeRegister_read (registers : RegisterFile) (destination k : W 4)
    (value : W 32) :
    (writeRegister registers destination value).read k =
      if k = destination ∧ destination ≠ 0 then value else registers.read k := by
  by_cases hd : destination = 0 <;> simp [hd, writeRegister]

/-! ## 実行可能な PC -/

/-- 逐次PCは現在のPCに4を足し、32ビットで折り返した値になる。

[アーキテクチャ状態](../../../../../../../specs/kagura/v1/cpu.md#1-アーキテクチャ状態) -/
theorem sequentialPC_value (p : W 32) :
    (sequentialPC p).val = (p.val + 4) % 2 ^ 32 := rfl

/-- Reset PC は4-byte境界にあり、reset state は `ExecState` に含まれる。

[アーキテクチャ状態](../../../../../../../specs/kagura/v1/cpu.md#1-アーキテクチャ状態) -/
theorem resetState_aligned : resetState.pc.val % 4 = 0 := by
  decide

/-- 整列した PC に `sequentialPC` を適用しても整列を保つ。

[アーキテクチャ状態](../../../../../../../specs/kagura/v1/cpu.md#1-アーキテクチャ状態) -/
theorem sequentialPC_aligned (pc : W 32) (hpc : pc.val % 4 = 0) :
    (sequentialPC pc).val % 4 = 0 := by
  rw [sequentialPC_value]
  omega

/-- `0xFFFFFFFC` の次の逐次 PC は wraparound して 0 になる。

[アーキテクチャ状態](../../../../../../../specs/kagura/v1/cpu.md#1-アーキテクチャ状態) -/
example : sequentialPC (⟨2 ^ 32 - 4, by decide⟩ : W 32) = 0 := by
  decide

/-- CPU 状態全体には非整列 PC を持つ状態も含まれる。

[アーキテクチャ状態](../../../../../../../specs/kagura/v1/cpu.md#1-アーキテクチャ状態) -/
example :
    let irregular : State := { pc := 1, registers := resetRegisters }
    irregular.pc.val % 4 = 1 := by
  decide

end Kagura.V1.CPU
