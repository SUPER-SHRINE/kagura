import Kagura.V1.CPU.Trace
import Kagura.V1.Proofs.CPU.Execution
import Kagura.V1.Proofs.CPU.Memory

namespace Kagura.V1.CPU

variable {β : Type} (machine : Machine β)

/-- `dataAccessWithTrace_result` はtrace付きdata accessの結果成分が既存規則と一致することを示す。

[CPU仕様 §13「Bus trace」](../../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem dataAccessWithTrace_result
    (operation : DataOperation) (width : Width) (address : W 32) (destination : W 4)
    (initial : State) (bus : β) :
    (dataAccessWithTrace machine operation width address destination initial bus).1 =
      dataAccess machine operation width address destination initial bus := by
  cases operation <;> simp [dataAccessWithTrace, dataAccess, dataAccessWith] <;> split <;> rfl

section AlignedDataTrace

variable (width : Width) (address : W 32) (destination : W 4) (initial : State) (bus : β)

/-- 整列したloadのtraceは要求addressとその実read応答を1件記録する。

[CPU仕様 §13「Bus trace」](../../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem dataAccessWithTrace_load_trace
    (aligned : address.val % width.bytes = 0) :
    (dataAccessWithTrace machine .load width address destination initial bus).2 =
      [traceEntryOfResult (.read address width) (read machine address width bus)] := by
  simp [dataAccessWithTrace, dataAccessWith, access, aligned]

/-- 整列したstoreのtraceは旧rdの切り詰め値と実write応答を1件記録する。

[CPU仕様 §13「Bus trace」](../../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem dataAccessWithTrace_store_trace
    (aligned : address.val % width.bytes = 0) :
    (dataAccessWithTrace machine .store width address destination initial bus).2 =
      [traceEntryOfResult
        (.write address width (truncateForWidth width (initial.registers.read destination)))
        (write machine address width
          (truncateForWidth width (initial.registers.read destination)) bus)] := by
  simp [dataAccessWithTrace, dataAccessWith, access, aligned]

end AlignedDataTrace

/-- 非整列data accessはbus requestを発行せずtraceを空にする。

[CPU仕様 §13「Bus trace」](../../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem dataAccessWithTrace_unaligned
    (operation : DataOperation) (width : Width) (address : W 32) (destination : W 4)
    (initial : State) (bus : β) (unaligned : address.val % width.bytes ≠ 0) :
    (dataAccessWithTrace machine operation width address destination initial bus).2 = [] := by
  simp [dataAccessWithTrace, dataAccessWith, unaligned]

/-- memory命令のtrace付き実行結果が既存memoryExecと一致することを示す。

[CPU仕様 §13「Bus trace」](../../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem memoryExecWithTrace_result
    (operation : DataOperation) (width : Width) (fields : Instruction)
    (state : ExecState) (bus : β) :
    (memoryExecWithTrace machine operation width fields state bus).1 =
      memoryExec machine operation width fields state bus := by
  simp [memoryExecWithTrace, memoryExec, dataAccessWithTrace_result]

/-- `executeValidWithTrace` の結果は全有効命令で既存dispatchと一致する。

[CPU仕様 §13「Bus trace」](../../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §7–§11](../../../../../../../specs/kagura/v1/cpu.md#7-算術命令) -/
theorem executeValidWithTrace_result
    (instruction : ValidInstruction) (state : ExecState) (bus : β) :
    (executeValidWithTrace machine instruction state bus).1 =
      executeValid machine instruction state bus := by
  unfold executeValidWithTrace
  split
  · rename_i operation width operationResult widthResult
    rw [memoryExecWithTrace_result, memory_dispatch machine instruction state bus
      operation width operationResult widthResult]
  · rfl

/-- `cpuExecWithTrace` の結果はfetch済みwordの既存実行結果と一致する。

[CPU仕様 §13「Bus trace」](../../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §6「不正命令」](../../../../../../../specs/kagura/v1/cpu.md#6-不正命令) -/
theorem cpuExecWithTrace_result (word : W 32)
    (state : ExecState) (bus : β) :
    (cpuExecWithTrace machine word state bus).1 = cpuExec machine word state bus := by
  cases decoded : decodeValid word with
  | none => simp [cpuExecWithTrace, cpuExec, exec, decoded]
  | some instruction =>
      simp [cpuExecWithTrace, cpuExec, exec, decoded, executeValidWithTrace_result]

section StepFetchTrace

variable (initial : State) (bus : β)

/-- `cpuStepWithTrace` の結果成分は任意CPU状態とbus状態でcpuStepに一致することを示す。

[CPU仕様 §13「Bus trace」](../../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §5「命令fetch」](../../../../../../../specs/kagura/v1/cpu.md#5-命令fetch) -/
theorem cpuStepWithTrace_result :
    (cpuStepWithTrace machine initial bus).1 = cpuStep machine initial bus := by
  unfold cpuStepWithTrace cpuStep step
  cases fetched : fetch machine initial bus with
  | none => rfl
  | some result =>
      cases result with
      | mk state response =>
          cases response with
          | fault => rfl
          | ok word next => simp [cpuExecWithTrace_result]

/-- 非整列PCのtraceは空で、CPU結果はfetch前の停止である。

[CPU仕様 §13「Bus trace」](../../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §5「命令fetch」](../../../../../../../specs/kagura/v1/cpu.md#5-命令fetch) -/
theorem cpuStepWithTrace_unaligned_pc (unaligned : initial.pc.val % 4 ≠ 0) :
    cpuStepWithTrace machine initial bus =
      (.stop initial bus (.unalignedPC initial.pc initial.pc), []) := by
  simp [cpuStepWithTrace, fetch, unaligned]

/-- fetch faultは実応答のentryだけをtraceへ加えて停止する。

[CPU仕様 §13「Bus trace」](../../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §5「命令fetch」](../../../../../../../specs/kagura/v1/cpu.md#5-命令fetch) -/
theorem cpuStepWithTrace_fetch_fault (aligned : initial.pc.val % 4 = 0)
    (fault : read machine initial.pc .word bus = .fault) :
    cpuStepWithTrace machine initial bus =
      (.stop initial bus (.busFault initial.pc initial.pc .fetch),
        [traceEntryOfResult (.read initial.pc .word)
          (.fault : Result β (Request.read initial.pc .word).Value)]) := by
  simp [cpuStepWithTrace, fetch, aligned, fault]

/-- fetch成功時の実行結果は、取得した命令語、開始時のCPU状態、fetch後のBus状態を
`cpuExec` に渡した結果と一致する。
traceではfetch entryの後に命令実行traceが続く。

[CPU仕様 §13「Bus trace」](../../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §5「命令fetch」](../../../../../../../specs/kagura/v1/cpu.md#5-命令fetch) -/
theorem cpuStepWithTrace_fetch_success (aligned : initial.pc.val % 4 = 0)
    (word : W 32) (busAfterFetch : β)
    (success : read machine initial.pc .word bus = .ok word busAfterFetch) :
    cpuStepWithTrace machine initial bus =
      (cpuExec machine word ⟨initial, aligned⟩ busAfterFetch,
       [traceEntryOfResult (.read initial.pc .word) (.ok word busAfterFetch)] ++
         (cpuExecWithTrace machine word ⟨initial, aligned⟩ busAfterFetch).2) := by
  simp [cpuStepWithTrace, fetch, aligned, success, cpuExecWithTrace_result]

end StepFetchTrace

/-- fetch済みの命令が不正なら、CPUとBusの状態を保ち、現在のPCを伴う `invalidInstruction` で停止する。
命令実行traceは空になる。

[CPU仕様 §13「Bus trace」](../../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §6「不正命令」](../../../../../../../specs/kagura/v1/cpu.md#6-不正命令) -/
theorem cpuExecWithTrace_invalid_trace
    (word : W 32) (state : ExecState) (bus : β)
    (invalid : decodeValid word = none) :
    cpuExecWithTrace machine word state bus =
      (.stop state.val bus (.invalidInstruction state.val.pc), []) := by
  simp [cpuExecWithTrace, invalid]

/-- memory lookupがない有効命令はdata requestを加えず、JZ faultもfetchだけを記録する。

[CPU仕様 §13「Bus trace」](../../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §7–§11](../../../../../../../specs/kagura/v1/cpu.md#7-算術命令) -/
theorem cpuExecWithTrace_nonmemory_trace
    (word : W 32) (state : ExecState) (bus : β) (instruction : ValidInstruction)
    (decoded : decodeValid word = some instruction)
    (nonmemory : memoryOperation instruction.val.mnemonic = none) :
    (cpuExecWithTrace machine word state bus).2 = [] := by
  simp [cpuExecWithTrace, decoded, executeValidWithTrace, nonmemory]

/-- memory命令のdata address不整列時はfetch entryだけがtraceへ残る。

[CPU仕様 §13「Bus trace」](../../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem cpuExecWithTrace_unaligned_data_trace
    (word : W 32) (state : ExecState) (bus : β) (instruction : ValidInstruction)
    (operation : DataOperation) (width : Width)
    (decoded : decodeValid word = some instruction)
    (operationResult : memoryOperation instruction.val.mnemonic = some operation)
    (widthResult : memoryWidth instruction.val.mnemonic = some width)
    (unaligned :
      (sourceSum state.val.registers instruction.val.source1 instruction.val.source2
        instruction.val.immediate).val % width.bytes ≠ 0) :
    (cpuExecWithTrace machine word state bus).2 = [] := by
  simp [cpuExecWithTrace, decoded, executeValidWithTrace, operationResult, widthResult,
    memoryExecWithTrace, dataAccessWithTrace_unaligned, unaligned]

/-- fetch済みmemory loadは要求addressと実read応答をdata entryに記録する。

[CPU仕様 §13「Bus trace」](../../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem cpuExecWithTrace_memory_load_trace
    (word : W 32) (state : ExecState) (bus : β) (instruction : ValidInstruction)
    (width : Width)
    (decoded : decodeValid word = some instruction)
    (operationResult : memoryOperation instruction.val.mnemonic = some .load)
    (widthResult : memoryWidth instruction.val.mnemonic = some width)
    (aligned :
      (sourceSum state.val.registers instruction.val.source1 instruction.val.source2
        instruction.val.immediate).val % width.bytes = 0) :
    let address := sourceSum state.val.registers instruction.val.source1 instruction.val.source2
      instruction.val.immediate
    (cpuExecWithTrace machine word state bus).2 =
      [traceEntryOfResult (.read address width) (read machine address width bus)] := by
  simp [cpuExecWithTrace, decoded, executeValidWithTrace, operationResult, widthResult,
    memoryExecWithTrace, dataAccessWithTrace_load_trace, aligned]

/-- fetch済みmemory storeは旧rdの下位幅と実write応答をdata entryに記録する。

[CPU仕様 §13「Bus trace」](../../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem cpuExecWithTrace_memory_store_trace
    (word : W 32) (state : ExecState) (bus : β) (instruction : ValidInstruction)
    (width : Width)
    (decoded : decodeValid word = some instruction)
    (operationResult : memoryOperation instruction.val.mnemonic = some .store)
    (widthResult : memoryWidth instruction.val.mnemonic = some width)
    (aligned :
      (sourceSum state.val.registers instruction.val.source1 instruction.val.source2
        instruction.val.immediate).val % width.bytes = 0) :
    let address := sourceSum state.val.registers instruction.val.source1 instruction.val.source2
      instruction.val.immediate
    let value := truncateForWidth width (state.val.registers.read instruction.val.destination)
    (cpuExecWithTrace machine word state bus).2 =
      [traceEntryOfResult (.write address width value) (write machine address width value bus)] := by
  simp [cpuExecWithTrace, decoded, executeValidWithTrace, operationResult, widthResult,
    memoryExecWithTrace, dataAccessWithTrace_store_trace, aligned]

/-- 1命令のdata access traceには高々一件だけentryが含まれる。

[CPU仕様 §13「Bus trace」](../../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem dataAccessWithTrace_length_le_one
    (operation : DataOperation) (width : Width) (address : W 32) (destination : W 4)
    (initial : State) (bus : β) :
    (dataAccessWithTrace machine operation width address destination initial bus).2.length ≤ 1 := by
  unfold dataAccessWithTrace dataAccessWith
  split
  · cases operation <;> exact Nat.le_refl 1
  · exact Nat.zero_le _

/-- fetch済み命令のdata trace長は高々一件である。

[CPU仕様 §13「Bus trace」](../../../../../../../specs/kagura/v1/cpu.md#13-bus-trace) -/
theorem cpuExecWithTrace_length_le_one
    (word : W 32) (state : ExecState) (bus : β) :
    (cpuExecWithTrace machine word state bus).2.length ≤ 1 := by
  unfold cpuExecWithTrace
  split
  · exact Nat.zero_le _
  · unfold executeValidWithTrace
    split
    · exact dataAccessWithTrace_length_le_one machine _ _ _ _ _ _
    · exact Nat.zero_le _

/-- cpuStepWithTraceは各試行にfetchを含めて高々二件のtraceを返す。

[CPU仕様 §13「Bus trace」](../../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §5「命令fetch」](../../../../../../../specs/kagura/v1/cpu.md#5-命令fetch) -/
theorem cpuStepWithTrace_length_le_two
    (initial : State) (bus : β) :
    (cpuStepWithTrace machine initial bus).2.length ≤ 2 := by
  unfold cpuStepWithTrace
  split
  · exact Nat.zero_le _
  · exact Nat.le_succ _
  · apply Nat.succ_le_succ
    apply cpuExecWithTrace_length_le_one

section StepMemoryTrace

variable (initial : State) (bus : β)

/-- 成功したr0 loadはreadを記録し、register fileを変えずに次PCをcommitする。

[CPU仕様 §13「Bus trace」](../../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem cpuStepWithTrace_load_r0_success (alignedPC : initial.pc.val % 4 = 0)
    (word : W 32) (busAfterFetch : β) (instruction : ValidInstruction) (width : Width)
    (fetchSuccess : read machine initial.pc .word bus = .ok word busAfterFetch)
    (decoded : decodeValid word = some instruction)
    (destination : instruction.val.destination = 0)
    (operationResult : memoryOperation instruction.val.mnemonic = some .load)
    (widthResult : memoryWidth instruction.val.mnemonic = some width)
    (alignedData :
      (sourceSum initial.registers instruction.val.source1 instruction.val.source2
        instruction.val.immediate).val % width.bytes = 0)
    (value : W width.bits) (busAfterRead : β)
    (readSuccess : read machine
      (sourceSum initial.registers instruction.val.source1 instruction.val.source2
        instruction.val.immediate) width busAfterFetch = .ok value busAfterRead) :
    let address := sourceSum initial.registers instruction.val.source1 instruction.val.source2
      instruction.val.immediate
    (cpuStepWithTrace machine initial bus).1 =
      .run ⟨sequentialPC initial.pc, initial.registers⟩ busAfterRead ∧
    (cpuStepWithTrace machine initial bus).2 =
      [traceEntryOfResult (.read initial.pc .word) (.ok word busAfterFetch),
        traceEntryOfResult (.read address width) (.ok value busAfterRead)] := by
  simp [cpuStepWithTrace, fetch, alignedPC, fetchSuccess, cpuExecWithTrace, decoded,
    executeValidWithTrace, operationResult, widthResult]
  simp [memoryExecWithTrace, dataAccessWithTrace, dataAccessWith, alignedData, access,
    readSuccess, readAccessResult, memoryResult, commitWrite, destination, writeRegister_zero]
  rfl

/-- faultしたstoreはfetch後busとCPU状態を保ち、試行write値を含む2件を記録する。

[CPU仕様 §13「Bus trace」](../../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem cpuStepWithTrace_store_fault (alignedPC : initial.pc.val % 4 = 0)
    (word : W 32) (busAfterFetch : β) (instruction : ValidInstruction) (width : Width)
    (fetchSuccess : read machine initial.pc .word bus = .ok word busAfterFetch)
    (decoded : decodeValid word = some instruction)
    (operationResult : memoryOperation instruction.val.mnemonic = some .store)
    (widthResult : memoryWidth instruction.val.mnemonic = some width)
    (alignedData :
      (sourceSum initial.registers instruction.val.source1 instruction.val.source2
        instruction.val.immediate).val % width.bytes = 0)
    (writeFault : write machine
      (sourceSum initial.registers instruction.val.source1 instruction.val.source2
        instruction.val.immediate) width
      (truncateForWidth width (initial.registers.read instruction.val.destination))
      busAfterFetch = .fault) :
    let address := sourceSum initial.registers instruction.val.source1 instruction.val.source2
      instruction.val.immediate
    let value := truncateForWidth width (initial.registers.read instruction.val.destination)
    (cpuStepWithTrace machine initial bus).1 =
      .stop initial busAfterFetch (.busFault initial.pc address (.data width .store)) ∧
    (cpuStepWithTrace machine initial bus).2 =
      [traceEntryOfResult (.read initial.pc .word) (.ok word busAfterFetch),
        traceEntryOfResult (β := β) (.write address width value) .fault] := by
  simp [cpuStepWithTrace, fetch, alignedPC, fetchSuccess, cpuExecWithTrace, decoded,
    executeValidWithTrace, operationResult, widthResult]
  simp [memoryExecWithTrace, dataAccessWithTrace, dataAccessWith, alignedData, access,
    writeFault, writeAccessResult, memoryResult]
  rfl

end StepMemoryTrace

end Kagura.V1.CPU
