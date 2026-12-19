import Kagura.V1.BusTrace

namespace Kagura.V1

section TraceValues

variable {β : Type} (a : W 32) (w : Width)

/-- traceの成功フラグは、応答がfaultでないことと同値である。

[CPU caseのbus trace](../../../../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace) -/
theorem traceEntryOfResult_succeeded_iff {β : Type} (t : Request)
    (q : Result β t.Value) :
    (traceEntryOfResult t q).succeeded = true ↔ q ≠ .fault := by
  cases q <;> simp [traceEntryOfResult, TraceEntry.succeeded]

/-- read entryは要求のoperation、address、widthを保持する。

[CPU caseのbus trace](../../../../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace) -/
theorem traceEntry_read_fields
    (q : Result β (Request.read a w).Value) :
    let e := traceEntryOfResult (.read a w) q
    e.operation = .read ∧ e.address = a ∧ e.width = w.bits := by
  cases q <;> exact ⟨rfl, rfl, rfl⟩

/-- write entryは要求のoperation、address、widthを保持する。

[CPU caseのbus trace](../../../../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace) -/
theorem traceEntry_write_fields (x : W w.bits)
    (q : Result β (Request.write a w x).Value) :
    let e := traceEntryOfResult (.write a w x) q
    e.operation = .write ∧ e.address = a ∧ e.width = w.bits := by
  cases q <;> exact ⟨rfl, rfl, rfl⟩

/-- 成功したbus応答をentryに記録すると、responseはその成功値になる。

[CPU caseのbus trace](../../../../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace) -/
theorem traceEntryOfResult_ok_response {β : Type} (request : Request)
    (value : request.Value) (next : β) :
    (traceEntryOfResult request (.ok value next)).response = some value := rfl

/-- faultしたbus応答をentryに記録すると、responseはnoneになる。

[CPU caseのbus trace](../../../../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace) -/
theorem traceEntryOfResult_fault_response {β : Type} (request : Request) :
    (traceEntryOfResult request (.fault : Result β request.Value)).response = none := rfl

/-- 成功したreadの32-bit trace値はzero-extendした応答値になる。

[CPU caseのbus trace](../../../../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace)
[runnerのbus値比較](../../../../../../specs/kagura/v1/conformance/runner-semantics.md#7-比較) -/
theorem traceEntry_read_ok_value32 (value : W w.bits) (next : β) :
    (traceEntryOfResult (.read a w) (.ok value next)).value32 =
      some (zeroExtend value) := rfl

/-- faultしたreadのtrace値はnoneになる。

[CPU caseのbus trace](../../../../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace) -/
theorem traceEntry_read_fault_value32 :
    (traceEntryOfResult (.read a w) (.fault : Result β (Request.read a w).Value)).value32 =
      none := rfl

/-- 成功したwriteのtrace値は要求時のwrite値をzero-extendして返す。

[CPU caseのbus trace](../../../../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace)
[runnerのbus値比較](../../../../../../specs/kagura/v1/conformance/runner-semantics.md#7-比較) -/
theorem traceEntry_write_ok_value32 (attempted : W w.bits) (next : β) :
    (traceEntryOfResult (.write a w attempted) (.ok () next)).value32 =
      some (zeroExtend attempted) := rfl

/-- faultしたwriteもtrace値として試行値をzero-extendして保持する。

[CPU caseのbus trace](../../../../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace)
[runnerのbus値比較](../../../../../../specs/kagura/v1/conformance/runner-semantics.md#7-比較) -/
theorem traceEntry_write_fault_value32 (attempted : W w.bits) :
    (traceEntryOfResult (.write a w attempted)
      (.fault : Result β (Request.write a w attempted).Value)).value32 =
      some (zeroExtend attempted) := rfl

end TraceValues

section AccessWithTrace

variable {β : Type} (m : Machine β) (request : Request)

/-- trace付き呼び出しの応答は通常のaccess応答と同じである。

[Bus「アクセス要求と応答」](../../../../../../specs/kagura/v1/bus.md#アクセス要求と応答) -/
theorem accessWithTrace_response (state : β) (prior : BusTrace) :
    (accessWithTrace m request state prior).1 = access m request state := rfl

/-- trace付き呼び出しの応答を適用した状態は通常のaccessと同じである。

[Bus「状態遷移と原子性」](../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
theorem accessWithTrace_after (state : β) (prior : BusTrace) :
    after state (accessWithTrace m request state prior).1 =
      after state (access m request state) := rfl

/-- trace付き呼び出しは既存prefixの後ろへ同じaccess応答からentryを1件追加する。

[CPU caseのbus trace](../../../../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace) -/
theorem accessWithTrace_trace (state : β) (prior : BusTrace) :
    (accessWithTrace m request state prior).2 =
      prior ++ [traceEntryOfResult request (access m request state)] := rfl

/-- trace entryの要求列は元のprefixの後ろへ要求を1件追加したものになる。

[CPU caseのbus trace](../../../../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace) -/
theorem accessWithTrace_requests (state : β) (prior : BusTrace) :
    (accessWithTrace m request state prior).2.map TraceEntry.request =
      prior.map TraceEntry.request ++ [request] := by
  rw [accessWithTrace_trace, List.map_append]
  cases access m request state <;> rfl

/-- 追加後のtraceから既存prefixを取り出せる。

[CPU caseのbus trace](../../../../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace) -/
theorem accessWithTrace_preserves_prefix (state : β) (prior : BusTrace) :
    ((accessWithTrace m request state prior).2).take prior.length = prior := by
  rw [accessWithTrace_trace]
  simp

/-- trace付き呼び出しは成功時もfault時も正確に1件追加する。

[CPU caseのbus trace](../../../../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace) -/
theorem accessWithTrace_length (state : β) (prior : BusTrace) :
    (accessWithTrace m request state prior).2.length = prior.length + 1 := by
  rw [accessWithTrace_trace]
  simp

end AccessWithTrace

/-! ## 呼び出し順序の例 -/

-- 成功した32-bit fetch後にdata faultが起きても、順序付きtraceとfetch後stateを保つ。
-- [CPU「命令fetch」](../../../../../../specs/kagura/v1/cpu.md#5-命令fetch)
-- [Bus「状態遷移と原子性」](../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性)
private def statefulFetchMachine : Machine Nat where
  region := fun address => if address.val < 4 then some 0 else none
  deviceAccept := fun _ _ => true
  readSuccess := fun _ _ state => (Fin.ofNat _ 0x73000004, state + 1)
  writeSuccess := fun _ _ _ state => state + 1

example :
    let fetch := accessWithTrace statefulFetchMachine (.read (0 : W 32) .word) 0 []
    let fetchState := after 0 fetch.1
    let data := accessWithTrace statefulFetchMachine (.read (4 : W 32) .word)
      fetchState fetch.2
    fetch.1 = .ok (0x73000004 : W 32) 1 ∧ fetchState = 1 ∧
      data.1 = .fault ∧
      data.2 = [⟨.read (0 : W 32) .word, some (0x73000004 : W 32)⟩,
        ⟨.read (4 : W 32) .word, none⟩] ∧
      after fetchState data.1 = fetchState := by
  exact ⟨rfl, rfl, rfl, rfl, rfl⟩

end Kagura.V1
