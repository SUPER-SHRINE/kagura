import Kagura.V1.CPU.Transition
import Kagura.V1.Proofs.CPU.State

namespace Kagura.V1.CPU

variable {β : Type}

/-- `faultTuple` はhost観測fieldを順に並べる。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
private def faultTuple (fault : FaultInfo) :
    String × W 32 × Option (W 32) × Option Nat × Option String :=
  (fault.faultName, fault.faultingPC, fault.address, fault.width, fault.operation)

/-- `executionResult_cases` は結果がRunResultまたはStopResultであると示す。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem executionResult_cases (result : ExecutionResult β) :
    RunResult result ∨ StopResult result := by
  cases result with
  | run cpu bus => exact Or.inl ⟨cpu, bus, rfl⟩
  | stop cpu bus fault => exact Or.inr ⟨cpu, bus, fault, rfl⟩

/-- `runResult_not_stopResult` は成功結果と停止結果が排他的であると示す。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem runResult_not_stopResult {result : ExecutionResult β} :
    RunResult result → ¬ StopResult result := by
  rintro ⟨cpu₁, bus₁, h₁⟩ ⟨cpu₂, bus₂, fault, h₂⟩
  cases h₁
  simp at h₂

/-- `exec_stop_preserves` は契約を満たすExecの停止時CPU、bus、PCを示す。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem exec_stop_preserves {exec : Exec β} (h : ExecPreservesOnStop exec)
    {word : W 32} {state : ExecState} {bus : β} {cpu : State} {bus' : β}
    {fault : FaultInfo} (resultEq : exec word state bus = .stop cpu bus' fault) :
    cpu = state.val ∧ bus' = bus ∧ fault.faultingPC = state.val.pc := by
  have hp := h word state bus
  rw [resultEq] at hp
  exact hp

/-- `step_stop_preserves` は契約を満たすStepの停止時CPU、bus、PCを示す。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem step_stop_preserves {step : Step β}
    {postFetch : State → β → Option β} (h : StepPreservesOnStop step postFetch)
    {initial : State} {bus₀ bus' : β} {cpu : State} {fault : FaultInfo}
    (resultEq : step initial bus₀ = .stop cpu bus' fault) :
    cpu = initial ∧ bus' = (postFetch initial bus₀).getD bus₀ ∧
      fault.faultingPC = initial.pc := by
  have hp := h initial bus₀
  rw [resultEq] at hp
  exact hp

/-- `preservesOnStop_iff` は停止結果に対する保持条件の必要十分条件を示す。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem preservesOnStop_iff (initial : State) (atFault : β)
    (cpu : State) (bus : β) (fault : FaultInfo) :
    PreservesOnStop initial atFault (.stop cpu bus fault) ↔
      cpu = initial ∧ bus = atFault ∧ fault.faultingPC = initial.pc := Iff.rfl

/-- `preservesOnStop_run` は成功結果に停止時保持条件が課されないことを示す。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem preservesOnStop_run (initial : State) (atFault : β)
    (cpu : State) (bus : β) : PreservesOnStop initial atFault (.run cpu bus) := True.intro

/-- `step_contract_rejects_old_bus` はfetch後busを示す契約がfetch前busを拒否する。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem step_contract_rejects_old_bus :
    ¬ StepPreservesOnStop
      (fun (state : State) (bus : Nat) => .stop state bus (.invalidInstruction state.pc))
      (fun _ bus => some (bus + 1)) := by
  intro contract
  have hbus := (preservesOnStop_iff resetState (8 : Nat) resetState 7
    (.invalidInstruction resetState.pc)).mp (contract resetState 7)
  have : 7 = 8 := hbus.2.1
  omega

/-- `commitWrite_spec` は成功commitのPCと全registerの値を示す。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem commitWrite_spec (initial : ExecState) (nextPC : W 32)
    (destination : W 4) (value : W 32) (bus : β) :
    ∃ cpu, commitWrite initial nextPC destination value bus = .run cpu bus ∧
      cpu.pc = nextPC ∧
      ∀ register, cpu.registers.read register =
        if register = destination ∧ destination ≠ 0 then value
        else initial.val.registers.read register := by
  refine ⟨⟨nextPC, writeRegister initial.val.registers destination value⟩, rfl, rfl, ?_⟩
  intro register
  exact writeRegister_read initial.val.registers destination register value

/-- `invalidInstruction_tuple` はInvalidInstructionのhost向け各fieldを確認する。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem invalidInstruction_tuple (pc : W 32) :
    faultTuple (.invalidInstruction pc) =
      ("INVALID_INSTRUCTION", pc, none, none, none) := rfl

section FaultAddresses

variable (pc address : W 32)

/-- `unalignedPC_tuple` はUnalignedPCのPCとaddress fieldを確認する。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem unalignedPC_tuple :
    faultTuple (.unalignedPC pc address) =
      ("UNALIGNED_PC", pc, some address, none, none) := rfl

/-- `unalignedAccess_tuple` はUnalignedAccessのfieldとload/store名を確認する。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem unalignedAccess_tuple (width : Width)
    (operation : DataOperation) :
    faultTuple (.unalignedAccess pc address width operation) =
      ("UNALIGNED_ACCESS", pc, some address, some width.bits,
        some (match operation with | .load => "load" | .store => "store")) := by
  cases operation <;> rfl

/-- `busFault_tuple` はBusFaultのfieldとfetch/load/store名を確認する。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem busFault_tuple (access : FaultAccess) :
    faultTuple (.busFault pc address access) =
      ("BUS_FAULT", pc, some address,
        some (match access with
          | .fetch => 32
          | .data width _ => width.bits),
        some (match access with
          | .fetch => "fetch"
          | .data _ .load => "load"
          | .data _ .store => "store")) := by
  cases access with
  | fetch => rfl
  | data width operation => cases operation <;> rfl

/-- `unalignedAccess_names` はloadとstoreのhost向け名称を区別する。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem unalignedAccess_names (width : Width) :
    FaultInfo.operation (.unalignedAccess pc address width .load) = some "load" ∧
    FaultInfo.operation (.unalignedAccess pc address width .store) = some "store" := by
  exact ⟨rfl, rfl⟩

/-- `unalignedAccess_widths` は3つの規定幅を8、16、32として観測する。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem unalignedAccess_widths (operation : DataOperation) :
    FaultInfo.width (.unalignedAccess pc address .byte operation) = some 8 ∧
    FaultInfo.width (.unalignedAccess pc address .half operation) = some 16 ∧
    FaultInfo.width (.unalignedAccess pc address .word operation) = some 32 := by
  exact ⟨rfl, rfl, rfl⟩

/-- `fetch_width_operation` はfetchの幅32とfetch operationを固定する。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem fetch_width_operation :
    FaultInfo.width (.busFault pc address .fetch) = some 32 ∧
    FaultInfo.operation (.busFault pc address .fetch) = some "fetch" := ⟨rfl, rfl⟩

end FaultAddresses

/-- `unalignedAccess_has_only_data_operations` はUnalignedAccessの操作型をload/storeに限定する。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem unalignedAccess_has_only_data_operations (operation : DataOperation) :
    operation = .load ∨ operation = .store := by
  cases operation <;> simp

/-- `prefetch_unaligned_address` はfetch前の整列faultでaddressが開始PCである。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem prefetch_unaligned_address (pc : W 32) :
    FaultInfo.address (.unalignedPC pc pc) = some pc := rfl

/-- `branch_unaligned_address` は分岐先addressを開始PCと別のfieldに保持する。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem branch_unaligned_address (pc target : W 32) :
    FaultInfo.faultingPC (.unalignedPC pc target) = pc ∧
    FaultInfo.address (.unalignedPC pc target) = some target := ⟨rfl, rfl⟩

/-- fetch前のPC整列faultとJZ分岐先faultで異なるaddress fieldを示す例。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
example :
    FaultInfo.address (.unalignedPC (2 : W 32) (2 : W 32)) = some 2 ∧
    FaultInfo.faultingPC (.unalignedPC (0 : W 32) (257 : W 32)) = 0 ∧
    FaultInfo.address (.unalignedPC (0 : W 32) (257 : W 32)) = some 257 := by
  decide

/-- fetch成功後の停止時にfetch応答のbus状態を保持する例。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
example :
    let initial := resetState
    let postFetch : State → Nat → Option Nat := fun _ _ => some 8
    let step : Step Nat := fun cpu _ => .stop cpu 8 (.invalidInstruction cpu.pc)
    let fault := FaultInfo.invalidInstruction initial.pc
    StepPreservesOnStop step postFetch ∧ step initial 7 = .stop initial 8 fault := by
  constructor
  · simp [StepPreservesOnStop, PreservesOnStop, FaultInfo.faultingPC]
  · rfl

/-- fetch前停止時にfetch前のbus状態を保持する例。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
example :
    let initial : State := { resetState with pc := 2 }
    let postFetch : State → Nat → Option Nat := fun _ _ => none
    let step : Step Nat := fun cpu bus => .stop cpu bus (.unalignedPC cpu.pc cpu.pc)
    let fault := FaultInfo.unalignedPC initial.pc initial.pc
    StepPreservesOnStop step postFetch ∧ step initial 7 = .stop initial 7 fault := by
  constructor
  · simp [StepPreservesOnStop, PreservesOnStop, FaultInfo.faultingPC]
  · rfl

/-- 旧source値と逐次PCを使ってregister更新を成功結果へcommitする例。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
example (initial : ExecState) (source destination : W 4) (bus : Nat) :
    let result := commitWrite initial (sequentialPC initial.val.pc) destination
      (initial.val.registers.read source) bus
    ∃ cpu, result = .run cpu bus ∧ cpu.pc = sequentialPC initial.val.pc ∧
      cpu.registers.read destination =
        if destination = 0 then initial.val.registers.read destination
        else initial.val.registers.read source := by
  dsimp
  obtain ⟨cpu, hresult, hpc, hregisters⟩ :=
    commitWrite_spec initial (sequentialPC initial.val.pc) destination
      (initial.val.registers.read source) bus
  refine ⟨cpu, hresult, hpc, ?_⟩
  by_cases hzero : destination = 0
  · simpa [hzero] using hregisters destination
  · simpa [hzero] using hregisters destination

end Kagura.V1.CPU
