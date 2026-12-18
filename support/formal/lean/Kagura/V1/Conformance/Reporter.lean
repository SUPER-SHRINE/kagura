import Kagura.V1.Bus

namespace Kagura.V1.Conformance.Reporter

/-- Hostが任意の32-bit値を設定できるTest Reporterのregister snapshot。

[Test Reporter](../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter) -/
structure State where
  status : W 32
  caseId : W 32
  detail : W 32
  reserved : W 32
  deriving DecidableEq, Repr

/-- reset時に4つのregisterをすべて0にする。

[Test Reporter](../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter) -/
def reset : State := ⟨0, 0, 0, 0⟩

/-- 成功したSTATUS writeの値をcase結果へ分類する。

[Test Reporter](../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter) -/
inductive Event where
  | pass
  | fail
  | invalid
  deriving DecidableEq, Repr

/-- guestがSTATUSへ書いた値をrunnerの結果へ対応付ける。

[Test Reporter](../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter) -/
def classify (value : W 32) : Event :=
  if value = 1 then .pass else if value = 2 then .fail else .invalid

/-- 書込みを受理するSTATUS、CASE_ID、DETAILのaddressと幅を判定する。

[Test Reporter](../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter) -/
def acceptsWrite (address : W 32) (width : Width) : Bool :=
  width = .word &&
    (address.val = 0xFFFFF000 || address.val = 0xFFFFF004 || address.val = 0xFFFFF008)

/-- Reporterのreadは受理せず、3つのwrite可能registerへのaligned 32-bit writeだけを受理する。

[Test Reporter](../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter) -/
def deviceAccept (request : Request) (_state : State) : Bool :=
  match request with
  | .read _ _ => false
  | .write address width _ => acceptsWrite address width

/-- 受理したregister writeを反映し、他のsnapshot値を保持する。

[Test Reporter](../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter) -/
def writeSuccess (address : W 32) (width : Width) (value : W width.bits)
    (state : State) : State :=
  match width, address.val with
  | .word, 0xFFFFF000 => { state with status := value }
  | .word, 0xFFFFF004 => { state with caseId := value }
  | .word, 0xFFFFF008 => { state with detail := value }
  | _, _ => state

/-- 成功したSTATUS writeだけを書込値で分類し、readとFaultにはeventを生じさせない。

[Test Reporter](../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter)
[runnerのstep実行loop](../../../../../../specs/kagura/v1/conformance/runner-semantics.md#5-step実行loop) -/
def eventForResponse {β : Type} {request : Request}
    (response : Result β request.Value) : Option Event :=
  match response, request with
  | .ok _ _, .write address .word value =>
      if address.val = 0xFFFFF000 then some (classify value) else none
  | _, _ => none

end Kagura.V1.Conformance.Reporter
