import Kagura.V1.CPU.Fetch

namespace Kagura.V1.CPU

/-- `invalidCmpImmediate` はCMP即値の比較指定または予約bitを検査する。

[CPU仕様 §6「不正命令」](../../../../../../specs/kagura/v1/cpu.md#6-不正命令) -/
def invalidCmpImmediate (immediate : W 16) : Bool :=
  bits immediate 1 0 (by decide) == 3 || bits immediate 15 3 (by decide) != 0

/-- `invalidShiftImmediate` はSHIFT即値のmodeまたは予約bitを検査する。

[CPU仕様 §6「不正命令」](../../../../../../specs/kagura/v1/cpu.md#6-不正命令) -/
def invalidShiftImmediate (immediate : W 16) : Bool :=
  bits immediate 15 14 (by decide) == 1 || bits immediate 13 5 (by decide) != 0

/-- `invalidImmediate` はCMPとSHIFTに限り即値の妥当性を検査する。

[CPU仕様 §6「不正命令」](../../../../../../specs/kagura/v1/cpu.md#6-不正命令) -/
def invalidImmediate (instruction : Instruction) : Bool :=
  match instruction.mnemonic with
  | .cmp => invalidCmpImmediate instruction.immediate
  | .shift => invalidShiftImmediate instruction.immediate
  | _ => false

/-- `ValidInstruction` は即値検査を通過した構造化命令を表す。

[CPU仕様 §6「不正命令」](../../../../../../specs/kagura/v1/cpu.md#6-不正命令) -/
abbrev ValidInstruction := { instruction : Instruction // invalidImmediate instruction = false }

/-- `decodeValid` はopcodeとCMP/SHIFT即値を検査して命令を返す。

[CPU仕様 §6「不正命令」](../../../../../../specs/kagura/v1/cpu.md#6-不正命令)
[命令encoding](../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
def decodeValid (word : W 32) : Option ValidInstruction :=
  match decode word with
  | none => none
  | some instruction =>
      if valid : invalidImmediate instruction = false then some ⟨instruction, valid⟩ else none

/-- `invalid` は予約opcodeまたは不正なCMP/SHIFT即値を検出する。

[CPU仕様 §6「不正命令」](../../../../../../specs/kagura/v1/cpu.md#6-不正命令) -/
def invalid (word : W 32) : Bool := (decodeValid word).isNone

/-- `ValidExec β` は妥当な命令だけを受け取る実行関数の型。

[CPU仕様 §6「不正命令」](../../../../../../specs/kagura/v1/cpu.md#6-不正命令)
[CPU仕様 §4「状態遷移」](../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
abbrev ValidExec (β : Type) := ValidInstruction → ExecState → β → ExecutionResult β

/-- `exec` は不正命令を停止結果へ写し、妥当な命令を実行関数へ渡す。

[CPU仕様 §6「不正命令」](../../../../../../specs/kagura/v1/cpu.md#6-不正命令)
[CPU仕様 §4「状態遷移」](../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
def exec {β : Type} (execute : ValidExec β) : Exec β := fun word state bus =>
  match decodeValid word with
  | none => .stop state.val bus (.invalidInstruction state.val.pc)
  | some instruction => execute instruction state bus

end Kagura.V1.CPU
