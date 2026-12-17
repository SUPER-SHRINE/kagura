import Kagura.V1.Word

namespace Kagura.V1.CPU

/-- `RegisterFile` は `r0..r15` の写像で、`r0` の値を常に 0 に保つ。

[アーキテクチャ状態](../../../../../../specs/kagura/v1/cpu.md#1-アーキテクチャ状態) -/
structure RegisterFile where
  read : W 4 → W 32
  r0_zero : read 0 = 0

/-- `resetRegisters` は reset 直後の全 register を表す。

[アーキテクチャ状態](../../../../../../specs/kagura/v1/cpu.md#1-アーキテクチャ状態) -/
def resetRegisters : RegisterFile where
  read := fun _ => 0
  r0_zero := rfl

/-- `writeRegister` は `r0` 以外の指定 register だけを書き換える。

[アーキテクチャ状態](../../../../../../specs/kagura/v1/cpu.md#1-アーキテクチャ状態) -/
def writeRegister (registers : RegisterFile) (destination : W 4) (value : W 32) : RegisterFile :=
  if hd : destination = 0 then registers
  else
    { read := fun k => if k = destination then value else registers.read k
      r0_zero := by
        have h0 : ¬(0 : W 4) = destination := by simpa [eq_comm] using hd
        simp [h0, registers.r0_zero] }

/-- `State` は PC と `r0` 制約付き register file からなる CPU 状態。

[アーキテクチャ状態](../../../../../../specs/kagura/v1/cpu.md#1-アーキテクチャ状態) -/
structure State where
  pc : W 32
  registers : RegisterFile

/-- `ExecState` は PC が 4-byte 境界にある CPU 状態。

[アーキテクチャ状態](../../../../../../specs/kagura/v1/cpu.md#1-アーキテクチャ状態) -/
abbrev ExecState := { state : State // state.pc.val % 4 = 0 }

/-- `resetState` は PC と全 register を 0 にする。

[アーキテクチャ状態](../../../../../../specs/kagura/v1/cpu.md#1-アーキテクチャ状態) -/
def resetState : State := { pc := 0, registers := resetRegisters }

/-- `sequentialPC` は 32-bit の加算後に wraparound する逐次 PC `P`。

[アーキテクチャ状態](../../../../../../specs/kagura/v1/cpu.md#1-アーキテクチャ状態) -/
def sequentialPC (pc : W 32) : W 32 :=
  ⟨(pc.val + 4) % 2 ^ 32, Nat.mod_lt _ (by decide)⟩

end Kagura.V1.CPU
