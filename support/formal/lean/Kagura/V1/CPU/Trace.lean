import Kagura.V1.CPU.Execution
import Kagura.V1.BusTrace

namespace Kagura.V1.CPU

/-- `dataAccessWithTrace` は整列したdata requestを一度実行し、同じ応答をtraceへ記録する。

[CPU仕様 §13「Bus trace」](../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §10「load/store命令」](../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
def dataAccessWithTrace {β : Type} (machine : Machine β) (operation : DataOperation)
    (width : Width) (address : W 32) (destination : W 4) (initial : State) (bus : β) :
    AccessResult β operation width × BusTrace :=
  dataAccessWith machine operation width address destination initial bus
    (fun result => (result, []))
    (fun request response result => (result, [traceEntryOfResult request response]))

/-- `memoryExecWithTrace` はmemory命令の一つの実行結果とdata traceを返す。

[CPU仕様 §13「Bus trace」](../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §10「load/store命令」](../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
def memoryExecWithTrace {β : Type} (machine : Machine β) (operation : DataOperation)
    (width : Width) (fields : Instruction) (state : ExecState) (bus : β) :
    ExecutionResult β × BusTrace :=
  let address := sourceSum state.val.registers fields.source1 fields.source2 fields.immediate
  let (result, trace) := dataAccessWithTrace machine operation width address fields.destination
    state.val bus
  (memoryResult operation width fields state result, trace)

/-- `executeValidWithTrace` は既存の命令dispatchを保ちmemory命令だけdata traceを加える。

[CPU仕様 §13「Bus trace」](../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §7–§11](../../../../../../specs/kagura/v1/cpu.md#7-算術命令) -/
def executeValidWithTrace {β : Type} (machine : Machine β) (instruction : ValidInstruction)
    (state : ExecState) (bus : β) : ExecutionResult β × BusTrace :=
  match memoryOperation instruction.val.mnemonic, memoryWidth instruction.val.mnemonic with
  | some operation, some width =>
      memoryExecWithTrace machine operation width instruction.val state bus
  | _, _ => (executeValid machine instruction state bus, [])

/-- `cpuExecWithTrace` はfetch済みwordの結果と追加bus traceを返す。

[CPU仕様 §13「Bus trace」](../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §6「不正命令」](../../../../../../specs/kagura/v1/cpu.md#6-不正命令) -/
def cpuExecWithTrace {β : Type} (machine : Machine β) (word : W 32)
    (state : ExecState) (bus : β) : ExecutionResult β × BusTrace :=
  match decodeValid word with
  | none => (.stop state.val bus (.invalidInstruction state.val.pc), [])
  | some instruction => executeValidWithTrace machine instruction state bus

/-- `cpuStepWithTrace` はcpuStepと同じ結果を返し、要求と応答のtraceを添える。

[CPU仕様 §13「Bus trace」](../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §5「命令fetch」](../../../../../../specs/kagura/v1/cpu.md#5-命令fetch) -/
def cpuStepWithTrace {β : Type} (machine : Machine β) :
    State → β → ExecutionResult β × BusTrace :=
  fun initial bus =>
    match fetch machine initial bus with
    | none =>
        (.stop initial bus (.unalignedPC initial.pc initial.pc), [])
    | some (_, .fault) =>
        (.stop initial bus (.busFault initial.pc initial.pc .fetch),
          [traceEntryOfResult (.read initial.pc .word)
            (.fault : Result β (Request.read initial.pc .word).Value)])
    | some (state, .ok word bus') =>
        let (result, trace) := cpuExecWithTrace machine word state bus'
        (result, traceEntryOfResult (.read initial.pc .word) (.ok word bus') :: trace)

end Kagura.V1.CPU
