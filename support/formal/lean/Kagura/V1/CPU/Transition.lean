import Kagura.V1.CPU.Encoding
import Kagura.V1.CPU.State
import Kagura.V1.Bus

namespace Kagura.V1.CPU

/-- `DataOperation` は §4 のdata accessであるloadまたはstoreを表す。

[CPU仕様 §4「状態遷移」](../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
inductive DataOperation where
  | load
  | store
  deriving DecidableEq, Repr

/-- `FaultAccess` はfetch、または幅と種類を持つdata accessを表す。fetchの幅は32 bitに固定される。

[CPU仕様 §4「状態遷移」](../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
inductive FaultAccess where
  | fetch
  | data (width : Width) (operation : DataOperation)
  deriving DecidableEq, Repr

/-- `FaultInfo` は停止理由とfaultに関連するfieldを表す。

[CPU仕様 §4「状態遷移」](../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
inductive FaultInfo where
  | invalidInstruction (pc : W 32)
  | unalignedPC (pc address : W 32)
  | unalignedAccess (pc address : W 32) (width : Width) (operation : DataOperation)
  | busFault (pc address : W 32) (access : FaultAccess)
  deriving DecidableEq, Repr

namespace FaultInfo

/-- `faultName` はFaultInfoをhost向けの仕様名へ写す。

[CPU仕様 §4「状態遷移」](../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
def faultName : FaultInfo → String
  | .invalidInstruction _ => "INVALID_INSTRUCTION"
  | .unalignedPC _ _ => "UNALIGNED_PC"
  | .unalignedAccess _ _ _ _ => "UNALIGNED_ACCESS"
  | .busFault _ _ _ => "BUS_FAULT"

/-- `faultingPC` はfaultを発生させた命令開始時のPCを返す。

[CPU仕様 §4「状態遷移」](../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
def faultingPC : FaultInfo → W 32
  | .invalidInstruction pc => pc
  | .unalignedPC pc _ => pc
  | .unalignedAccess pc _ _ _ => pc
  | .busFault pc _ _ => pc

/-- `address` は関連addressを返し、fieldのないfaultではnoneを返す。

[CPU仕様 §4「状態遷移」](../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
def address : FaultInfo → Option (W 32)
  | .invalidInstruction _ => none
  | .unalignedPC _ address => some address
  | .unalignedAccess _ address _ _ => some address
  | .busFault _ address _ => some address

/-- `width` はfaultの幅をbit数で返し、幅fieldのないfaultではnoneを返す。

[CPU仕様 §4「状態遷移」](../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
def width : FaultInfo → Option Nat
  | .invalidInstruction _ => none
  | .unalignedPC _ _ => none
  | .unalignedAccess _ _ width _ => some width.bits
  | .busFault _ _ .fetch => some 32
  | .busFault _ _ (.data width _) => some width.bits

/-- `operation` はhost向けのアクセス名を返し、fieldのないfaultではnoneを返す。

[CPU仕様 §4「状態遷移」](../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
def operation : FaultInfo → Option String
  | .invalidInstruction _ => none
  | .unalignedPC _ _ => none
  | .unalignedAccess _ _ _ .load => some "load"
  | .unalignedAccess _ _ _ .store => some "store"
  | .busFault _ _ .fetch => some "fetch"
  | .busFault _ _ (.data _ .load) => some "load"
  | .busFault _ _ (.data _ .store) => some "store"

end FaultInfo

/-- `ExecutionResult β` は成功状態または停止時に保持する状態を表す。

[CPU仕様 §4「状態遷移」](../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
inductive ExecutionResult (β : Type) where
  | run (cpu : State) (bus : β)
  | stop (cpu : State) (bus : β) (fault : FaultInfo)

/-- `RunResult result` はresultが成功構築子であることを表す。

[CPU仕様 §4「状態遷移」](../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
def RunResult {β : Type} (result : ExecutionResult β) : Prop :=
  ∃ cpu bus, result = .run cpu bus

/-- `StopResult result` はresultが停止構築子であることを表す。

[CPU仕様 §4「状態遷移」](../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
def StopResult {β : Type} (result : ExecutionResult β) : Prop :=
  ∃ cpu bus fault, result = .stop cpu bus fault

/-- `Step β` はfetchを含む1命令実行試行の型を表す。

[CPU仕様 §4「状態遷移」](../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
abbrev Step (β : Type) := State → β → ExecutionResult β

/-- `Exec β` はfetch済みwordの実行試行の型を表す。

[CPU仕様 §4「状態遷移」](../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
abbrev Exec (β : Type) := W 32 → ExecState → β → ExecutionResult β

/-- `PreservesOnStop initial atFault result` は停止時のCPU、bus、PC保持条件。

[CPU仕様 §4「状態遷移」](../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
def PreservesOnStop {β : Type} (initial : State) (atFault : β) :
    ExecutionResult β → Prop
  | .run _ _ => True
  | .stop cpu bus fault => cpu = initial ∧ bus = atFault ∧ fault.faultingPC = initial.pc

/-- `ExecPreservesOnStop exec` はfetch済み実行の停止時保持条件。

[CPU仕様 §4「状態遷移」](../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
def ExecPreservesOnStop {β : Type} (exec : Exec β) : Prop :=
  ∀ word state bus, PreservesOnStop state.val bus (exec word state bus)

/-- `StepPreservesOnStop step postFetch` は停止時の初期CPUと該当bus状態の保持条件。
`postFetch`はfetch成功後のbus状態を返し、noneはfetch前の状態を選ぶ。

[CPU仕様 §4「状態遷移」](../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
def StepPreservesOnStop {β : Type} (step : Step β)
    (postFetch : State → β → Option β) : Prop :=
  ∀ initial bus, PreservesOnStop initial ((postFetch initial bus).getD bus)
    (step initial bus)

/-- `commitWrite` はregister書き込みとPCを一つの成功結果としてcommitする。

[CPU仕様 §4「状態遷移」](../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
def commitWrite {β : Type} (initial : ExecState) (nextPC : W 32) (destination : W 4)
    (value : W 32) (bus : β) : ExecutionResult β :=
  .run ⟨nextPC, writeRegister initial.val.registers destination value⟩ bus

end Kagura.V1.CPU
