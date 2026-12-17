import Kagura.V1.CPU.Transition

namespace Kagura.V1.CPU

/-- `fetch` はPCが整列している場合にだけ32-bit命令readを要求する。

[CPU仕様 §5「命令fetch」](../../../../../../specs/kagura/v1/cpu.md#5-命令fetch) -/
def fetch {β : Type} (machine : Machine β) (initial : State) (bus : β) :
    Option (ExecState × Result β (W 32)) :=
  if aligned : initial.pc.val % 4 = 0 then
    some (⟨initial, aligned⟩, read machine initial.pc .word bus)
  else none

/-- `postFetch` は停止時保持契約で参照するfetch成功後のbus状態を返す。

[CPU仕様 §5「命令fetch」](../../../../../../specs/kagura/v1/cpu.md#5-命令fetch)
[CPU仕様 §4「状態遷移」](../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
def postFetch {β : Type} (machine : Machine β) (initial : State) (bus : β) :
    Option β :=
  match fetch machine initial bus with
  | none => none
  | some (_, .fault) => none
  | some (_, .ok _ bus') => some bus'

/-- `step` は整列検査、単一fetch、成功後のExecを仕様順に合成する。

[CPU仕様 §5「命令fetch」](../../../../../../specs/kagura/v1/cpu.md#5-命令fetch) -/
def step {β : Type} (machine : Machine β) (exec : Exec β) : Step β :=
  fun initial bus =>
    match fetch machine initial bus with
    | none => .stop initial bus (.unalignedPC initial.pc initial.pc)
    | some (_, .fault) => .stop initial bus (.busFault initial.pc initial.pc .fetch)
    | some (state, .ok word bus') => exec word state bus'

end Kagura.V1.CPU
