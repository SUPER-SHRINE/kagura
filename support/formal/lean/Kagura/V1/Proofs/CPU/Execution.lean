import Kagura.V1.CPU.Execution
import Kagura.V1.RAM
import Kagura.V1.Proofs.CPU.State
import Kagura.V1.Proofs.CPU.Invalid

namespace Kagura.V1.CPU

variable {β : Type} (m : Machine β)

/-- `good` は成功PCの整列または停止時の保持条件を表す。

[CPU仕様 §7–§12](../../../../../../../specs/kagura/v1/cpu.md#12-初期化と実行列) -/
private def good (initial : State) (bus : β) : ExecutionResult β → Prop
  | .run next _ => next.pc.val % 4 = 0
  | .stop cpu atBus fault =>
      cpu = initial ∧ atBus = bus ∧ fault.faultingPC = initial.pc

/-- `memory_good` はmemory命令の成功PC整列とfault停止保持をまとめて示す。

[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令)
[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
private theorem memory_good (o : DataOperation) (w : Width)
    (i : Instruction) (s : ExecState) (b : β) :
    good s.val b (memoryExec m o w i s b) := by
  have hp := sequentialPC_aligned s.val.pc s.property
  let a := sourceSum s.val.registers i.source1 i.source2 i.immediate
  have haDef : a = sourceSum s.val.registers i.source1 i.source2 i.immediate := rfl
  by_cases ha : a.val % w.bytes = 0
  · cases o with
    | load =>
        cases h : read m a w b <;>
          simp [memoryExec, memoryResult, dataAccess, dataAccessWith, access, readAccessResult, ← haDef, ha, h, good, commitWrite,
            FaultInfo.faultingPC, hp]
    | store =>
        cases h : write m a w (truncateForWidth w (s.val.registers.read i.destination)) b <;>
          simp [memoryExec, memoryResult, dataAccess, dataAccessWith, access, writeAccessResult, ← haDef, ha, h, good,
            FaultInfo.faultingPC, hp]
  · simp [memoryExec, memoryResult, dataAccess, dataAccessWith, ← haDef, ha, good, FaultInfo.faultingPC]

/-- `jump_good` はJZがPC整列を保ち、taken misalignment faultでstateを保つ。

[CPU仕様 §11「jump命令」](../../../../../../../specs/kagura/v1/cpu.md#11-jump命令) -/
private theorem jump_good (i : Instruction) (s : ExecState) (b : β) :
    good s.val b (jumpExec i s b) := by
  unfold jumpExec
  dsimp only
  split
  · exact sequentialPC_aligned _ s.property
  · split
    · assumption
    · exact ⟨rfl, rfl, rfl⟩

/-- `alu_good` はALU成功時にaligned逐次PCをcommitする。

[CPU仕様 §7「算術命令」](../../../../../../../specs/kagura/v1/cpu.md#7-算術命令) -/
private theorem alu_good (o : ALUOperation) (i : Instruction) (s : ExecState)
    (b : β) : good s.val b (aluExec o i s b) := by
  cases o <;> exact sequentialPC_aligned _ s.property

/-- `executeValid_good` は全12命令の停止保持と成功PC整列を示す。

[CPU仕様 §7–§12](../../../../../../../specs/kagura/v1/cpu.md#12-初期化と実行列) -/
private theorem executeValid_good (i : ValidInstruction)
    (s : ExecState) (b : β) : good s.val b (executeValid m i s b) := by
  unfold executeValid
  dsimp only
  cases i.val.mnemonic <;> first | apply alu_good | apply memory_good | apply jump_good

/-- `cpuExec_stop_preserves` は実CPU実行のfault時CPU、bus、PC保持を示す。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem cpuExec_stop_preserves : ExecPreservesOnStop (cpuExec m) := by
  apply exec_preserves_on_stop
  intro instruction state bus
  have h := executeValid_good m instruction state bus
  cases result : executeValid m instruction state bus with
  | run cpu bus' => trivial
  | stop cpu bus' fault =>
      have hp : cpu = state.val ∧ bus' = bus ∧ fault.faultingPC = state.val.pc := by
        simpa [good, result] using h
      exact hp

/-- `cpuStep_stop_preserves` はfetchを含む実CPU stepのfault時保持を示す。

[CPU仕様 §5「命令fetch」](../../../../../../../specs/kagura/v1/cpu.md#5-命令fetch)
[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem cpuStep_stop_preserves :
    StepPreservesOnStop (cpuStep m) (postFetch m) := by
  apply step_preserves_on_stop
  exact cpuExec_stop_preserves m

/-- `cpuStep_run_aligned` はCPU step成功時の次PCが命令境界にあることを示す。

[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移)
[CPU仕様 §5「命令fetch」](../../../../../../../specs/kagura/v1/cpu.md#5-命令fetch) -/
theorem cpuStep_run_aligned (s t : State) (b c : β)
    (h : cpuStep m s b = .run t c) : t.pc.val % 4 = 0 := by
  obtain ⟨ha, word, b₁, _, he⟩ := (step_run_iff m (cpuExec m) s t b c).mp h
  unfold cpuExec exec at he
  cases hd : decodeValid word with
  | none => simp [hd] at he
  | some i =>
      simp [hd] at he
      have hp := executeValid_good m i ⟨s, ha⟩ b₁
      rw [he] at hp
      exact hp

section ResetExecution

variable (bus : β) (keep : Nat → State → β → Bool)

/-- `runFromReset_zero` は第0試行の状態をresetと初期busにする。

[CPU仕様 §12「初期化と実行列」](../../../../../../../specs/kagura/v1/cpu.md#12-初期化と実行列) -/
theorem runFromReset_zero :
    runFromReset m bus keep 0 = some (resetState, bus) := rfl

/-- `attemptAt` は開始状態が存在するとき、その `cpuStep` 結果を成功・停止ともに返す。

[CPU仕様 §12「初期化と実行列」](../../../../../../../specs/kagura/v1/cpu.md#12-初期化と実行列) -/
theorem attemptAt_some_iff (n : Nat) (result : ExecutionResult β) :
    attemptAt m bus keep n = some result ↔
      ∃ s b, runFromReset m bus keep n = some (s, b) ∧ cpuStep m s b = result := by
  simp only [attemptAt, Option.map_eq_some_iff, Prod.exists]

/-- `attemptAt` が `none` を返すのは、その試行の開始状態が存在しないときに限る。

[CPU仕様 §12「初期化と実行列」](../../../../../../../specs/kagura/v1/cpu.md#12-初期化と実行列) -/
theorem attemptAt_none_iff (n : Nat) :
    attemptAt m bus keep n = none ↔ runFromReset m bus keep n = none := by
  cases start : runFromReset m bus keep n <;> simp [attemptAt, start]

/-- `runFromReset_next_iff` は次の試行状態が存在する条件を直前の成功と継続許可へ分解する。

[CPU仕様 §12「初期化と実行列」](../../../../../../../specs/kagura/v1/cpu.md#12-初期化と実行列) -/
theorem runFromReset_next_iff (n : Nat) (s : State) (c : β) :
    runFromReset m bus keep (n + 1) = some (s, c) ↔
      attemptAt m bus keep n = some (.run s c) ∧ keep n s c = true := by
  cases previous : runFromReset m bus keep n with
  | none => simp [runFromReset, attemptAt, previous]
  | some p =>
      obtain ⟨old, prior⟩ := p
      cases h : cpuStep m old prior with
      | stop => simp [runFromReset, attemptAt, previous, h]
      | run t d =>
          by_cases k : keep n t d = true <;>
            simp [runFromReset, attemptAt, previous, h, k] <;> grind

/-- `runFromReset_indexed_aligned` は実行列の存在する各状態がalignedである。

[CPU仕様 §12「初期化と実行列」](../../../../../../../specs/kagura/v1/cpu.md#12-初期化と実行列) -/
theorem runFromReset_indexed_aligned (n : Nat) (s : State) (c : β)
    (h : runFromReset m bus keep n = some (s, c)) : s.pc.val % 4 = 0 := by
  cases n with
  | zero =>
      simp [runFromReset_zero] at h
      rw [← h.1]
      exact resetState_aligned
  | succ n =>
      obtain ⟨res, _⟩ := (runFromReset_next_iff ..).mp h
      obtain ⟨_, _, _, step⟩ := (attemptAt_some_iff ..).mp res
      exact cpuStep_run_aligned _ _ _ _ _ step

/-- `runFromReset_terminal` は終了後の全てのindexで状態が存在しないことを示す。

[CPU仕様 §12「初期化と実行列」](../../../../../../../specs/kagura/v1/cpu.md#12-初期化と実行列) -/
theorem runFromReset_terminal (n : Nat)
    (halted : runFromReset m bus keep n = none) (k : Nat) :
    runFromReset m bus keep (n + k) = none := by
  induction k with
  | zero => exact halted
  | succ k ih => rw [Nat.add_succ, runFromReset, ih]

end ResetExecution

/-- `memory_dispatch` はmnemonicに対応する幅・操作のlookupを実際のdispatchへ結ぶ。

[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem memory_dispatch (i : ValidInstruction)
    (s : ExecState) (b : β) (o : DataOperation) (w : Width)
    (ho : memoryOperation i.val.mnemonic = some o)
    (hw : memoryWidth i.val.mnemonic = some w) :
    executeValid m i s b = memoryExec m o w i.val s b := by
  unfold executeValid
  dsimp only
  cases h : i.val.mnemonic <;> rw [h] at ho hw <;> cases ho <;> cases hw <;> rfl

/-- 有効な命令のencodingを実行すると、命令名ごとの実行規則に従う。
算術・比較・shiftは旧register値を使い、指定された `rd` と逐次PCをcommitする。

[CPU仕様 §2「命令encoding」](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding)
[CPU仕様 §7–§11](../../../../../../../specs/kagura/v1/cpu.md#7-算術命令) -/
theorem cpuExec_instruction_rule {β : Type} (machine : Machine β)
    (instruction : ValidInstruction) (state : ExecState) (bus : β) :
    let fields := instruction.val
    let registers := state.val.registers
    let nextPC := sequentialPC state.val.pc
    let left := registers.read fields.source1
    let right := registers.read fields.source2
    let commit := fun value => commitWrite state nextPC fields.destination value bus
    cpuExec machine (encodeInstruction fields) state bus =
      match fields.mnemonic with
      | .add => commit (sourceSum registers fields.source1 fields.source2 fields.immediate)
      | .nand => commit (nand32 left right)
      | .shift => commit (shiftValue left right fields.immediate)
      | .mul => commit (low32 ((left.val * right.val : Nat) : Int))
      | .ldb => memoryExec machine .load .byte fields state bus
      | .ldh => memoryExec machine .load .half fields state bus
      | .ldw => memoryExec machine .load .word fields state bus
      | .stb => memoryExec machine .store .byte fields state bus
      | .sth => memoryExec machine .store .half fields state bus
      | .stw => memoryExec machine .store .word fields state bus
      | .jz => jumpExec fields state bus
      | .cmp => commit (cmpValue left right fields.immediate) := by
  have decoded : decodeValid (encodeInstruction instruction.val) = some instruction :=
    (decodeValid_eq_some_iff _ instruction).2 rfl
  dsimp only [cpuExec]
  rw [exec_valid _ _ _ _ instruction decoded]
  unfold executeValid
  dsimp only
  cases instruction.val.mnemonic <;> rfl

/-- Test RAMでSTWしたwordを続くLDWが読み戻す。

[CPU仕様 §10「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令)
[Test RAM](../../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram) -/
example :
    let mem := RAM.writeMemory 4 .word 0x74000100
      (RAM.writeMemory 0 .word 0xB3000100 (fun _ => 0))
    let initial : State := ⟨0, writeRegister resetRegisters 3 0x12345678⟩
    (match cpuStep RAM.machine initial mem with
    | .stop .. => none
    | .run s m =>
      match cpuStep RAM.machine s m with
      | .stop .. => none
      | .run cpu ram => some (cpu.pc.val, (cpu.registers.read 4).val, (ram 256).val)) =
      some (8, 0x12345678, 0x78) := by
  decide

end Kagura.V1.CPU
