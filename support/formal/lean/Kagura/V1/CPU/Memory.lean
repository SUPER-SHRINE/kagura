import Kagura.V1.CPU.Common
import Kagura.V1.CPU.Transition

namespace Kagura.V1.CPU

/-- `memoryWidth` は6 load/store命令に対応するデータ幅を返す。

[CPU仕様 §10「load/store命令」](../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
def memoryWidth : Mnemonic → Option Width
  | .ldb | .stb => some .byte
  | .ldh | .sth => some .half
  | .ldw | .stw => some .word
  | _ => none

/-- `memoryOperation` はload/store命令のアクセス種別を返す。

[CPU仕様 §10「load/store命令」](../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
def memoryOperation : Mnemonic → Option DataOperation
  | .ldb | .ldh | .ldw => some .load
  | .stb | .sth | .stw => some .store
  | _ => none

/-- `AccessResult` は停止、幅付きload成功、store成功を操作と幅に応じて型で分ける。

[CPU仕様 §10「load/store命令」](../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
inductive AccessResult (β : Type) : DataOperation → Width → Type where
  | stopped {operation : DataOperation} {width : Width}
      (state : State) (bus : β) (fault : FaultInfo) : AccessResult β operation width
  | loaded (width : Width) (value : W width.bits) (bus : β) : AccessResult β .load width
  | stored (width : Width) (bus : β) : AccessResult β .store width

/-- `truncateForWidth` は値の下位byte、half、wordを幅付き値として取り出す。

[CPU仕様 §10「load/store命令」](../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
def truncateForWidth (width : Width) (value : W 32) : W width.bits :=
  ⟨value.val % 2 ^ width.bits, Nat.mod_lt _ (Nat.pow_pos (by decide))⟩

/-- `readAccessResult` はBusのread応答をloadの成功値または停止理由へ写す。

[CPU仕様 §10「load/store命令」](../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
def readAccessResult {β : Type} (width : Width) (address : W 32)
    (initial : State) (bus : β) (result : Result β (W width.bits)) :
    AccessResult β .load width :=
  match result with
  | .fault => .stopped initial bus (.busFault initial.pc address (.data width .load))
  | .ok value next => .loaded width value next

/-- `writeAccessResult` はBusのwrite応答をstoreの成功状態または停止理由へ写す。

[CPU仕様 §10「load/store命令」](../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
def writeAccessResult {β : Type} (width : Width) (address : W 32)
    (initial : State) (bus : β) (result : Result β Unit) :
    AccessResult β .store width :=
  match result with
  | .fault => .stopped initial bus (.busFault initial.pc address (.data width .store))
  | .ok _ next => .stored width next

/-- 整列したアクセスは1件の要求と応答を結果とともに渡す。非整列時に渡すのは停止結果だけである。

[CPU仕様 §10「load/store命令」](../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
def dataAccessWith {β α : Type} (machine : Machine β) (operation : DataOperation)
    (width : Width) (address : W 32) (destination : W 4) (initial : State) (bus : β) :
    (AccessResult β operation width → α) →
    ((request : Request) → Result β request.Value → AccessResult β operation width → α) → α :=
  fun noRequest withRequest =>
    if address.val % width.bytes = 0 then
      match (generalizing := true) operation with
      | .load =>
          let request := Request.read address width
          let response := access machine request bus
          withRequest request response (readAccessResult width address initial bus response)
      | .store =>
          let value := truncateForWidth width (initial.registers.read destination)
          let request := Request.write address width value
          let response := access machine request bus
          withRequest request response (writeAccessResult width address initial bus response)
    else noRequest (.stopped initial bus (.unalignedAccess initial.pc address width operation))

/-- `dataAccess` は任意CPU状態を受け、整列検査後にBusへ単一のload/storeを行う。

[CPU仕様 §10「load/store命令」](../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
def dataAccess {β : Type} (machine : Machine β) (operation : DataOperation)
    (width : Width) (address : W 32) (destination : W 4) (initial : State) (bus : β) :
    AccessResult β operation width :=
  dataAccessWith machine operation width address destination initial bus
    id (fun _ _ result => result)

/-- `memoryResult` はload/storeのBus応答を既存のCPU commit規則へ写す。

[CPU仕様 §10「load/store命令」](../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
def memoryResult {β : Type} (operation : DataOperation) (width : Width)
    (fields : Instruction) (state : ExecState)
    (result : AccessResult β operation width) : ExecutionResult β :=
  let initial := state.val
  match result with
  | .stopped cpu atBus fault => .stop cpu atBus fault
  | .loaded _ value next => commitWrite state (sequentialPC initial.pc) fields.destination
      (zeroExtend value) next
  | .stored _ next => .run ⟨sequentialPC initial.pc, initial.registers⟩ next

/-- `memoryExec` はloadでゼロ拡張した値を書き、storeではregisterを保ってPCを進める。

[CPU仕様 §10「load/store命令」](../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
def memoryExec {β : Type} (machine : Machine β) (operation : DataOperation) (width : Width)
    (fields : Instruction) (state : ExecState) (bus : β) : ExecutionResult β :=
  let address := sourceSum state.val.registers fields.source1 fields.source2 fields.immediate
  memoryResult operation width fields state
    (dataAccess machine operation width address fields.destination state.val bus)

end Kagura.V1.CPU
