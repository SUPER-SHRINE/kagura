import Kagura.V1.CPU.Memory

namespace Kagura.V1.CPU

variable {β : Type} (machine : Machine β)

/-- `dataAccess_unaligned` は非整列addressでBusを呼ばず初期stateとbusを保つ。

[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem dataAccess_unaligned (operation : DataOperation)
    (width : Width) (address : W 32) (destination : W 4) (initial : State) (bus : β)
    (unaligned : address.val % width.bytes ≠ 0) :
    dataAccess machine operation width address destination initial bus =
      .stopped initial bus (.unalignedAccess initial.pc address width operation) := by
  simp [dataAccess, dataAccessWith, unaligned]

/-- `truncateForWidth` はstore値の下位 `w.bits` bitを返す。

[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem truncateForWidth_value (w : Width) (value : W 32) :
    (truncateForWidth w value).val = value.val % 2 ^ w.bits := rfl

/-- `memory_parameters` は6命令の幅とload/store種別を仕様どおりに対応させる。

[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem memory_parameters :
    memoryWidth .ldb = some .byte ∧ memoryOperation .ldb = some .load ∧
    memoryWidth .ldh = some .half ∧ memoryOperation .ldh = some .load ∧
    memoryWidth .ldw = some .word ∧ memoryOperation .ldw = some .load ∧
    memoryWidth .stb = some .byte ∧ memoryOperation .stb = some .store ∧
    memoryWidth .sth = some .half ∧ memoryOperation .sth = some .store ∧
    memoryWidth .stw = some .word ∧ memoryOperation .stw = some .store := by
  decide

/-- アクセス種別と幅の定義域はいずれも6つのload/store命令に限られる。

[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem memory_domains (mnemonic : Mnemonic) :
    let outside := mnemonic ∉ [Mnemonic.ldb, .ldh, .ldw, .stb, .sth, .stw]
    (memoryOperation mnemonic = none ↔ outside) ∧ (memoryWidth mnemonic = none ↔ outside) := by
  cases mnemonic <;> decide

section AlignedAccess

variable (width : Width) (address : W 32) (destination : W 4) (initial : State) (bus : β)

/-- `dataAccess_load_fault` は整列したBus faultでCPU入力とbusを保つ。

[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem dataAccess_load_fault
    (aligned : address.val % width.bytes = 0)
    (fault : read machine address width bus = .fault) :
    dataAccess machine .load width address destination initial bus =
      .stopped initial bus (.busFault initial.pc address (.data width .load)) := by
  simp [dataAccess, dataAccessWith, access, readAccessResult, aligned, fault]

/-- `dataAccess_load_success` は整列した成功load値と応答後busを保持する。

[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem dataAccess_load_success (next : β)
    (value : W width.bits) (aligned : address.val % width.bytes = 0)
    (success : read machine address width bus = .ok value next) :
    dataAccess machine .load width address destination initial bus = .loaded width value next := by
  simp [dataAccess, dataAccessWith, access, readAccessResult, aligned, success]

/-- `dataAccess_store_success` は成功storeで応答後busを返す。

[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem dataAccess_store_success (next : β)
    (aligned : address.val % width.bytes = 0)
    (success : write machine address width
      (truncateForWidth width (initial.registers.read destination)) bus = .ok () next) :
    dataAccess machine .store width address destination initial bus = .stored width next := by
  simp [dataAccess, dataAccessWith, access, writeAccessResult, aligned, success]

/-- `dataAccess_store_fault` はstore faultで旧bus状態とCPU状態を保持する。

[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem dataAccess_store_fault
    (aligned : address.val % width.bytes = 0)
    (fault : write machine address width
      (truncateForWidth width (initial.registers.read destination)) bus = .fault) :
    dataAccess machine .store width address destination initial bus =
      .stopped initial bus (.busFault initial.pc address (.data width .store)) := by
  simp [dataAccess, dataAccessWith, access, writeAccessResult, aligned, fault]

end AlignedAccess

/-- `memoryExec` は実効addressへの `dataAccess` が返す停止状態とfault情報をそのまま返す。

[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem memoryExec_stop (operation : DataOperation)
    (width : Width) (instruction : Instruction) (state : ExecState) (bus : β)
    (stoppedState : State) (stoppedBus : β) (fault : FaultInfo)
    (stopped : dataAccess machine operation width
      (sourceSum state.val.registers instruction.source1 instruction.source2 instruction.immediate)
      instruction.destination state.val bus = .stopped stoppedState stoppedBus fault) :
    memoryExec machine operation width instruction state bus =
      .stop stoppedState stoppedBus fault := by
  simp only [memoryExec, stopped, memoryResult]

/-- `memoryExec_load_success` はload成功値をゼロ拡張して `rd` とPCをcommitする。

[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem memoryExec_load_success (width : Width)
    (instruction : Instruction) (state : ExecState) (bus next : β)
    (value : W width.bits)
    (aligned : (sourceSum state.val.registers instruction.source1 instruction.source2
      instruction.immediate).val % width.bytes = 0)
    (success : read machine
      (sourceSum state.val.registers instruction.source1 instruction.source2 instruction.immediate)
      width bus = .ok value next) :
    memoryExec machine .load width instruction state bus =
      commitWrite state (sequentialPC state.val.pc) instruction.destination
        (zeroExtend value) next := by
  simp only [memoryExec, memoryResult,
    dataAccess_load_success machine width _ instruction.destination state.val bus next value aligned success]

/-- `memoryExec_store_success` は成功storeでregisterを保ちbus応答後状態をcommitする。

[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem memoryExec_store_success (width : Width)
    (instruction : Instruction) (state : ExecState) (bus next : β)
    (aligned : (sourceSum state.val.registers instruction.source1 instruction.source2
      instruction.immediate).val % width.bytes = 0)
    (success : write machine
      (sourceSum state.val.registers instruction.source1 instruction.source2 instruction.immediate)
      width (truncateForWidth width (state.val.registers.read instruction.destination)) bus =
        .ok () next) :
    memoryExec machine .store width instruction state bus =
      .run ⟨sequentialPC state.val.pc, state.val.registers⟩ next := by
  simp only [memoryExec, memoryResult,
    dataAccess_store_success machine width _ instruction.destination state.val bus next aligned success]

/-- `memoryExec_load_fault` はaligned load faultでCPUとdata busを保持する。

[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem memoryExec_load_fault (width : Width)
    (instruction : Instruction) (state : ExecState) (bus : β)
    (aligned : (sourceSum state.val.registers instruction.source1 instruction.source2
      instruction.immediate).val % width.bytes = 0)
    (fault : read machine
      (sourceSum state.val.registers instruction.source1 instruction.source2 instruction.immediate)
      width bus = .fault) :
    memoryExec machine .load width instruction state bus =
      .stop state.val bus (.busFault state.val.pc
        (sourceSum state.val.registers instruction.source1 instruction.source2 instruction.immediate)
        (.data width .load)) := by
  apply memoryExec_stop
  exact dataAccess_load_fault machine width _ instruction.destination state.val bus aligned fault

/-- 8-bit loadの値を変えずに32-bit registerへ渡す具体例。

[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
example : zeroExtend (w := .byte) (⟨173, by decide⟩ : W 8) = (173 : W 32) := by decide

/-- byte/half storeは値の下位8/16 bitを保持する。

[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
example :
    truncateForWidth .byte (0x12345678 : W 32) = 0x78 ∧
    truncateForWidth .half (0x12345678 : W 32) = 0x5678 := by
  decide

end Kagura.V1.CPU
