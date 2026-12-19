import Kagura.V1.CPU.Jump
import Kagura.V1.Proofs.CPU.State
import Kagura.V1.Proofs.CPU.Common

namespace Kagura.V1.CPU

/-- `jumpTarget` は逐次PCまたは旧 `R(s₂)` に符号付きoffsetを加え、32 bitへ折り返す。

[CPU仕様 §11「jump命令」](../../../../../../../specs/kagura/v1/cpu.md#11-jump命令) -/
theorem jumpTarget_spec (state : ExecState) (instruction : Instruction) :
    let base := if instruction.source2 = 0 then sequentialPC state.val.pc
      else state.val.registers.read instruction.source2
    jumpTarget state instruction =
      low32 ((base.val : Int) + 4 * sext16 instruction.immediate) := rfl

/-- `relative_jump_aligned` はaligned PCからのrelative JZ targetがalignedである。

[CPU仕様 §11「jump命令」](../../../../../../../specs/kagura/v1/cpu.md#11-jump命令) -/
theorem relative_jump_aligned (pc : W 32) (immediate : W 16)
    (aligned : pc.val % 4 = 0) :
    (low32 ((sequentialPC pc).val + 4 * sext16 immediate)).val % 4 = 0 := by
  have hp := sequentialPC_aligned pc aligned
  have hw := low32_spec ((sequentialPC pc).val + 4 * sext16 immediate)
  omega

/-- 条件falseのJZはtarget検査なしで逐次PCへ進む。

[CPU仕様 §11「jump命令」](../../../../../../../specs/kagura/v1/cpu.md#11-jump命令) -/
theorem jump_not_taken_spec {β : Type} (instruction : Instruction) (state : ExecState) (bus : β)
    (nonzero : state.val.registers.read instruction.source1 ≠ 0) :
    jumpExec instruction state bus =
      .run ⟨sequentialPC state.val.pc, state.val.registers⟩ bus := by
  simp [jumpExec, nonzero]

/-- `jump_taken_spec` は条件成立かつ整列時だけtargetと逐次PC linkをcommitする。

[CPU仕様 §11「jump命令」](../../../../../../../specs/kagura/v1/cpu.md#11-jump命令) -/
theorem jump_taken_spec {β : Type} (instruction : Instruction) (state : ExecState) (bus : β)
    (zero : state.val.registers.read instruction.source1 = 0)
    (aligned : (jumpTarget state instruction).val % 4 = 0) :
    jumpExec instruction state bus =
      commitWrite state (jumpTarget state instruction) instruction.destination
        (sequentialPC state.val.pc) bus := by
  simp [jumpExec, zero, aligned]

/-- `jump_unaligned_indirect_stops` はtaken indirect targetの非整列をfaultにする。

[CPU仕様 §11「jump命令」](../../../../../../../specs/kagura/v1/cpu.md#11-jump命令) -/
theorem jump_unaligned_indirect_stops {β : Type} (instruction : Instruction)
    (state : ExecState) (bus : β)
    (zero : state.val.registers.read instruction.source1 = 0)
    (bad : (jumpTarget state instruction).val % 4 ≠ 0) :
    instruction.source2 ≠ 0 ∧ jumpExec instruction state bus =
      .stop state.val bus (.unalignedPC state.val.pc (jumpTarget state instruction)) := by
  constructor
  · intro relative
    apply bad
    simpa [jumpTarget_spec, relative] using
      relative_jump_aligned state.val.pc instruction.immediate state.property
  · simp [jumpExec, zero, bad]

/-- relative JZは負の即値を4倍して逐次PCへ加える。

[CPU仕様 §11「jump命令」](../../../../../../../specs/kagura/v1/cpu.md#11-jump命令) -/
example :
    jumpTarget ⟨⟨8, resetRegisters⟩, by decide⟩ ⟨.jz, 3, 0, 0, 0xFFFE⟩ = 4 := by
  decide

/-- 間接JZで分岐条件が成立し、分岐先が非整列のとき、PCとレジスタを更新せずに停止する。

[CPU仕様 §11「jump命令」](../../../../../../../specs/kagura/v1/cpu.md#11-jump命令)
[規範ケース](../../../../../../../specs/kagura/v1/conformance/cases/cpu/jz/jz-indirect-unaligned/case.toml) -/
example :
    let regs := writeRegister (writeRegister resetRegisters 2 0x101) 3 0xDEADBEEF
    let initial : ExecState := ⟨⟨0, regs⟩, by decide⟩
    jumpExec ⟨.jz, 3, 1, 2, 0⟩ initial (7 : Nat) =
      .stop initial.val 7 (.unalignedPC 0 0x101) := by
  rfl

end Kagura.V1.CPU
