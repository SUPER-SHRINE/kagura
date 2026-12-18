import Kagura.V1.Conformance.Reporter

namespace Kagura.V1.Conformance.Reporter

/-- reset時にReporter snapshotのすべての値が0になる。

[Test Reporter](../../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter) -/
theorem reset_fields :
    reset.status = (0 : W 32) ∧ reset.caseId = (0 : W 32) ∧
      reset.detail = (0 : W 32) ∧ reset.reserved = (0 : W 32) := by
  exact ⟨rfl, rfl, rfl, rfl⟩

/-- STATUS値1をPASSに分類する。

[Test Reporter](../../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter) -/
theorem classify_pass : classify (1 : W 32) = .pass := by decide

/-- STATUS値2をFAILに分類する。

[Test Reporter](../../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter) -/
theorem classify_fail : classify (2 : W 32) = .fail := by decide

/-- STATUS値1/2以外をinvalid reportに分類する。

[Test Reporter](../../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter) -/
theorem classify_invalid (value : W 32) (hone : value ≠ 1) (htwo : value ≠ 2) :
    classify value = .invalid := by
  simp [classify, hone, htwo]

/-- ReporterはSTATUS、CASE_ID、DETAILへのaligned word writeだけを受理する。

[Test Reporter](../../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter) -/
theorem deviceAccept_write_iff (address : W 32) (width : Width) (value : W width.bits)
    (state : State) :
    deviceAccept (.write address width value) state = true ↔
      width = .word ∧
        (address.val = 0xFFFFF000 ∨ address.val = 0xFFFFF004 ∨ address.val = 0xFFFFF008) := by
  simp [deviceAccept, acceptsWrite, Bool.and_eq_true, or_assoc]

/-- Reporterのreadは初期register値によらず拒否される。

[Test Reporter](../../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter)
[Bus「状態遷移と原子性」](../../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
theorem read_not_accepted (address : W 32) (width : Width) (state : State) :
    deviceAccept (.read address width) state = false := rfl

/-- STATUS、CASE_ID、DETAILへの成功writeは対応するsnapshot fieldを更新する。

[Test Reporter](../../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter) -/
theorem update_status_id_detail (value : W 32) (state : State) :
    writeSuccess 0xFFFFF000 .word value state = { state with status := value } ∧
    writeSuccess 0xFFFFF004 .word value state = { state with caseId := value } ∧
    writeSuccess 0xFFFFF008 .word value state = { state with detail := value } := by
  exact ⟨rfl, rfl, rfl⟩

/-- Reporter accessのFaultはtermination eventを生じさせない。

[Test Reporter](../../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter)
[runnerのstep実行loop](../../../../../../../specs/kagura/v1/conformance/runner-semantics.md#5-step実行loop) -/
theorem fault_has_no_event {β : Type} {request : Request} :
    eventForResponse (β := β) (request := request) .fault = none := by
  cases request <;> rfl

/-- 成功応答では、STATUSへのword writeだけが書込値の分類eventを返す。

[Test Reporter](../../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter)
[runnerのstep実行loop](../../../../../../../specs/kagura/v1/conformance/runner-semantics.md#5-step実行loop) -/
theorem ok_event {β : Type} (request : Request) (value : request.Value) (next : β) :
    eventForResponse (request := request) (.ok value next) =
      match request with
      | .write address .word value =>
          if address.val = 0xFFFFF000 then some (classify value) else none
      | _ => none := by
  cases request with
  | read address width => rfl
  | write address width value => cases width <;> rfl

end Kagura.V1.Conformance.Reporter
