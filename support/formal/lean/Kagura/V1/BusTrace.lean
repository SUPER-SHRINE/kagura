import Kagura.V1.Bus

namespace Kagura.V1

/-- Bus traceが示す操作種別。

[CPU caseのbus trace](../../../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace) -/
inductive TraceOperation where
  | read
  | write
  deriving DecidableEq, Repr

/-- 1回のbus accessとその観測応答を保持するentry。

[CPU caseのbus trace](../../../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace)
[Bus「アクセス要求と応答」](../../../../../specs/kagura/v1/bus.md#アクセス要求と応答) -/
structure TraceEntry where
  request : Request
  response : Option request.Value

/-- 1 instruction step内のentryを発行順に並べたbus trace。

[CPU caseのbus trace](../../../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace)
[runnerのsetup順序](../../../../../specs/kagura/v1/conformance/runner-semantics.md#4-setup順序) -/
abbrev BusTrace := List TraceEntry

/-- Entryのoperationをreadまたはwriteとして返す。

[CPU caseのbus trace](../../../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace) -/
def TraceEntry.operation (entry : TraceEntry) : TraceOperation :=
  match entry.request with
  | .read .. => .read
  | .write .. => .write

/-- Entryの開始byte addressを返す。

[CPU caseのbus trace](../../../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace) -/
def TraceEntry.address (entry : TraceEntry) : W 32 := entry.request.address

/-- Entryのアクセス幅をbit数で返す。

[CPU caseのbus trace](../../../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace) -/
def TraceEntry.width (entry : TraceEntry) : Nat := entry.request.width.bits

/-- 応答が存在する場合に成功を返す。

[CPU caseのbus trace](../../../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace) -/
def TraceEntry.succeeded (entry : TraceEntry) : Bool := entry.response.isSome

/-- 期待trace値と比較する32-bit値を返す。read faultでは値を返さず、writeでは試行値を返す。

[CPU caseのbus trace](../../../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace)
[runnerのbus値比較](../../../../../specs/kagura/v1/conformance/runner-semantics.md#7-比較) -/
def TraceEntry.value32 (entry : TraceEntry) : Option (W 32) :=
  match entry with
  | ⟨.read _ w, response⟩ => response.map (zeroExtend (w := w))
  | ⟨.write _ w attempted, _⟩ => some (zeroExtend (w := w) attempted)

/-- 元要求と応答からtrace entryを作る。

[CPU caseのbus trace](../../../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace)
[Bus「状態遷移と原子性」](../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
def traceEntryOfResult {β : Type} (request : Request)
    (result : Result β request.Value) : TraceEntry :=
  match result with
  | .ok value _ => ⟨request, some value⟩
  | .fault => ⟨request, none⟩

/-- Bus accessを1回実行し、同じ応答から1 entryをtrace末尾に追加する。

[CPU caseのbus trace](../../../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace)
[Bus「受理条件」](../../../../../specs/kagura/v1/bus.md#受理条件) -/
def accessWithTrace {β : Type} (m : Machine β) (request : Request) (state : β)
    (prior : BusTrace) : Result β request.Value × BusTrace :=
  let q := access m request state
  (q, prior ++ [traceEntryOfResult request q])

end Kagura.V1
