import Kagura.V1.CPU.Fetch
import Kagura.V1.RAM

namespace Kagura.V1.CPU

section FetchMachine

variable {β : Type} (machine : Machine β)

/-- `fetch_none_iff_unaligned` はfetch要求がない条件をPC非整列と同値にする。

[CPU仕様 §5「命令fetch」](../../../../../../../specs/kagura/v1/cpu.md#5-命令fetch) -/
theorem fetch_none_iff_unaligned (initial : State) (bus : β) :
    fetch machine initial bus = none ↔ initial.pc.val % 4 ≠ 0 := by
  simp [fetch]

/-- `fetch_aligned_eq` は整列PCのfetch応答がword幅のreadと一致することを示す。

[CPU仕様 §5「命令fetch」](../../../../../../../specs/kagura/v1/cpu.md#5-命令fetch) -/
theorem fetch_aligned_eq (initial : State)
    (bus : β) (aligned : initial.pc.val % 4 = 0) :
    fetch machine initial bus =
      some (⟨initial, aligned⟩, read machine initial.pc .word bus) := by
  unfold fetch
  rw [dite_eq_left aligned]
  rfl

/-- `step_unaligned` は非整列PCならbus要求前に元状態で停止する。

[CPU仕様 §5「命令fetch」](../../../../../../../specs/kagura/v1/cpu.md#5-命令fetch) -/
theorem step_unaligned (exec : Exec β)
    (initial : State) (bus : β) (unaligned : initial.pc.val % 4 ≠ 0) :
    step machine exec initial bus =
      .stop initial bus (.unalignedPC initial.pc initial.pc) := by
  simp [step, fetch, unaligned]

/-- `step_fetch_fault` は整列PCで失敗したfetchをfetch BusFaultへ写す。

[CPU仕様 §5「命令fetch」](../../../../../../../specs/kagura/v1/cpu.md#5-命令fetch) -/
theorem step_fetch_fault (exec : Exec β)
    (initial : State) (bus : β) (aligned : initial.pc.val % 4 = 0)
    (failed : read machine initial.pc .word bus = .fault) :
    step machine exec initial bus =
      .stop initial bus (.busFault initial.pc initial.pc .fetch) := by
  simp [step, fetch, aligned, failed]

/-- `step_fetch_success` は成功応答のwordと更新busをExecへ渡す。

[CPU仕様 §5「命令fetch」](../../../../../../../specs/kagura/v1/cpu.md#5-命令fetch) -/
theorem step_fetch_success (exec : Exec β)
    (initial : State) (bus : β) (aligned : initial.pc.val % 4 = 0)
    (word : W 32) (bus' : β)
    (success : read machine initial.pc .word bus = .ok word bus') :
    step machine exec initial bus = exec word ⟨initial, aligned⟩ bus' := by
  simp [step, fetch, aligned, success]

/-- `step_run_iff` はstep成功の必要十分条件を整列、fetch成功、Exec成功に分解する。

[CPU仕様 §5「命令fetch」](../../../../../../../specs/kagura/v1/cpu.md#5-命令fetch) -/
theorem step_run_iff (exec : Exec β)
    (initial target : State) (bus bus' : β) :
    step machine exec initial bus = .run target bus' ↔
      ∃ (aligned : initial.pc.val % 4 = 0) (word : W 32) (fetchedBus : β),
        read machine initial.pc .word bus = .ok word fetchedBus ∧
        exec word ⟨initial, aligned⟩ fetchedBus = .run target bus' := by
  constructor
  · intro run
    by_cases aligned : initial.pc.val % 4 = 0
    · cases hread : read machine initial.pc .word bus with
      | fault => simp [step, fetch, aligned, hread] at run
      | ok word fetchedBus =>
        exact ⟨aligned, word, fetchedBus, rfl,
          by simpa [step, fetch, aligned, hread] using run⟩
    · simp [step, fetch, aligned] at run
  · rintro ⟨aligned, word, fetchedBus, hread, execRun⟩
    simpa [step, fetch, aligned, hread] using execRun

/-- `postFetch_eq` は成功readだけが更新後busを停止保持契約へ渡すことを示す。

[CPU仕様 §5「命令fetch」](../../../../../../../specs/kagura/v1/cpu.md#5-命令fetch)
[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem postFetch_eq (initial : State)
    (bus : β) :
    postFetch machine initial bus =
      if initial.pc.val % 4 = 0 then
        match read machine initial.pc .word bus with
        | .fault => none
        | .ok _ bus' => some bus'
      else none := by
  by_cases aligned : initial.pc.val % 4 = 0
  · unfold postFetch
    rw [fetch_aligned_eq machine initial bus aligned, ite_eq_left aligned]
    cases read machine initial.pc .word bus <;> rfl
  · simp [postFetch, fetch, aligned]

/-- `step_preserves_on_stop` はExec契約からStepの停止保持を導く。

[CPU仕様 §5「命令fetch」](../../../../../../../specs/kagura/v1/cpu.md#5-命令fetch)
[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem step_preserves_on_stop (exec : Exec β)
    (contract : ExecPreservesOnStop exec) :
    StepPreservesOnStop (step machine exec) (postFetch machine) := by
  intro initial bus
  unfold PreservesOnStop step postFetch
  by_cases aligned : initial.pc.val % 4 = 0
  · rw [fetch_aligned_eq machine initial bus aligned]
    cases hread : read machine initial.pc .word bus with
    | fault => simp [FaultInfo.faultingPC]
    | ok word bus' => exact contract word ⟨initial, aligned⟩ bus'
  · rw [(fetch_none_iff_unaligned machine initial bus).mpr aligned]
    exact ⟨rfl, rfl, rfl⟩

/-- `step_stop_preserves_after_fetch` はfetch成功後のStopをExec契約で特徴づける。

[CPU仕様 §5「命令fetch」](../../../../../../../specs/kagura/v1/cpu.md#5-命令fetch)
[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem step_stop_preserves_after_fetch (exec : Exec β)
    (contract : ExecPreservesOnStop exec)
    (initial cpu : State) (bus bus' : β) (fault : FaultInfo)
    (aligned : initial.pc.val % 4 = 0)
    (word : W 32) (fetchedBus : β)
    (fetchSuccess : read machine initial.pc .word bus = .ok word fetchedBus)
    (stopped : step machine exec initial bus = .stop cpu bus' fault) :
    cpu = initial ∧ bus' = fetchedBus ∧ fault.faultingPC = initial.pc := by
  rw [step_fetch_success machine exec initial bus aligned word fetchedBus fetchSuccess] at stopped
  have hcontract := contract word ⟨initial, aligned⟩ fetchedBus
  rw [stopped] at hcontract
  exact hcontract

end FetchMachine

/-- 整列PCがTest RAMの割当て範囲外ならreadがfaultになる例。

[CPU仕様 §5「命令fetch」](../../../../../../../specs/kagura/v1/cpu.md#5-命令fetch)
[Test RAM](../../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram) -/
example :
    fetch RAM.machine { resetState with pc := 65536 } (fun _ => (0 : W 8)) =
      some (⟨{ resetState with pc := 65536 }, by decide⟩, .fault) := by
  rfl

/-- PC 2はfetch応答を求めず、UnalignedPCで直ちに停止する例。

[CPU仕様 §5「命令fetch」](../../../../../../../specs/kagura/v1/cpu.md#5-命令fetch) -/
example (machine : Machine Nat) (exec : Exec Nat) :
    step machine exec { resetState with pc := 2 } 7 =
      .stop { resetState with pc := 2 } 7 (.unalignedPC 2 2) := by
  exact step_unaligned machine exec _ _ (by decide)

/-- fetch成功時の停止は更新busを保ち、開始PCをfaultへ記録するtoy machine例。

[CPU仕様 §5「命令fetch」](../../../../../../../specs/kagura/v1/cpu.md#5-命令fetch)
[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
example :
    let toy : Machine Nat := {
      region := fun _ => some 0
      deviceAccept := fun _ _ => true
      readSuccess := fun _ width bus =>
        match width with
        | .byte => (⟨7, by decide⟩, bus + 1)
        | .half => (⟨7, by decide⟩, bus + 1)
        | .word => (⟨0x60000000, by decide⟩, bus + 1)
      writeSuccess := fun _ _ _ bus => bus
    }
    let exec : Exec Nat := fun word state bus =>
      if word.val = 0x60000000 then .stop state.val bus (.invalidInstruction state.val.pc)
      else .run state.val bus
    step toy exec resetState 7 = .stop resetState 8 (.invalidInstruction 0) := by
  rfl

end Kagura.V1.CPU
