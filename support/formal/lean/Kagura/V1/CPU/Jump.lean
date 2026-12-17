import Kagura.V1.CPU.Common
import Kagura.V1.CPU.Transition

namespace Kagura.V1.CPU

/-- `jumpTarget` はJZ即値をrelativeまたは間接基準へ加えた32-bit分岐先を返す。

[CPU仕様 §11「jump命令」](../../../../../../specs/kagura/v1/cpu.md#11-jump命令) -/
def jumpTarget (state : ExecState) (fields : Instruction) : W 32 :=
  let base := if fields.source2 = 0 then sequentialPC state.val.pc
    else state.val.registers.read fields.source2
  low32 ((base.val : Int) + 4 * sext16 fields.immediate)

/-- `jumpExec` はJZ条件、分岐先整列検査、taken時のlink register更新を実行する。

[CPU仕様 §11「jump命令」](../../../../../../specs/kagura/v1/cpu.md#11-jump命令) -/
def jumpExec {β : Type} (fields : Instruction) (state : ExecState) (bus : β) :
    ExecutionResult β :=
  let initial := state.val
  let next := sequentialPC initial.pc
  if initial.registers.read fields.source1 != 0 then
    .run ⟨next, initial.registers⟩ bus
  else
    let target := jumpTarget state fields
    if _aligned : target.val % 4 = 0 then
      commitWrite state target fields.destination next bus
    else
      .stop initial bus (.unalignedPC initial.pc target)

end Kagura.V1.CPU
