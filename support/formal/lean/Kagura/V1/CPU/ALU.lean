import Kagura.V1.CPU.Invalid
import Kagura.V1.CPU.Common

namespace Kagura.V1.CPU

/-- `nand32` はBitVecのANDとbit反転で32-bitのNANDを求める。

[CPU仕様 §7「算術命令」](../../../../../../specs/kagura/v1/cpu.md#7-算術命令) -/
def nand32 (x y : W 32) : W 32 :=
  (~~~(BitVec.ofFin x &&& BitVec.ofFin y)).toFin

/-- `cmpValue` は妥当なCMP即値に従って比較し、必要なら結果を反転して0または1にする。

[CPU仕様 §8「比較命令」](../../../../../../specs/kagura/v1/cpu.md#8-比較命令) -/
def cmpValue (left right : W 32) (immediate : W 16) : W 32 :=
  let mode := bits immediate 1 0 (by decide)
  let invert := bits immediate 2 2 (by decide) == 1
  let base := if mode == 0 then left.val == right.val
    else if mode == 1 then signed32 left < signed32 right
    else left.val < right.val
  if base != invert then 1 else 0

/-- `shiftValue` はvalid SHIFTのmodeと即値から32-bitシフト結果を求める。

[CPU仕様 §9「SHIFT命令」](../../../../../../specs/kagura/v1/cpu.md#9-shift命令) -/
def shiftValue (left right : W 32) (immediate : W 16) : W 32 :=
  let amount := (right.val + bits immediate 4 0 (by decide)) % 32
  let mode := bits immediate 15 14 (by decide)
  if mode == 0 then low32 ((left.val * 2 ^ amount : Nat) : Int)
  else if mode == 2 then ⟨left.val / 2 ^ amount, by
    exact Nat.lt_of_le_of_lt (Nat.div_le_self _ _) left.isLt⟩
  else low32 (signed32 left / (2 ^ amount : Int))

/-- `ALUOperation` は算術、比較、shift命令だけを表す。

[CPU仕様 §7「算術命令」](../../../../../../specs/kagura/v1/cpu.md#7-算術命令)
[CPU仕様 §8「比較命令」](../../../../../../specs/kagura/v1/cpu.md#8-比較命令)
[CPU仕様 §9「SHIFT命令」](../../../../../../specs/kagura/v1/cpu.md#9-shift命令) -/
inductive ALUOperation where
  | add | nand | mul | cmp | shift
  deriving DecidableEq, Repr

/-- `aluExec` はALU命令をcommitする。

[CPU仕様 §7「算術命令」](../../../../../../specs/kagura/v1/cpu.md#7-算術命令)
[CPU仕様 §8「比較命令」](../../../../../../specs/kagura/v1/cpu.md#8-比較命令)
[CPU仕様 §9「SHIFT命令」](../../../../../../specs/kagura/v1/cpu.md#9-shift命令) -/
def aluExec {β : Type} (operation : ALUOperation) (fields : Instruction)
    (state : ExecState) (bus : β) :
    ExecutionResult β :=
  let regs := state.val.registers
  let next := sequentialPC state.val.pc
  let left := regs.read fields.source1
  let right := regs.read fields.source2
  match operation with
  | .add => commitWrite state next fields.destination
      (sourceSum regs fields.source1 fields.source2 fields.immediate) bus
  | .nand => commitWrite state next fields.destination (nand32 left right) bus
  | .mul => commitWrite state next fields.destination
      (low32 ((left.val * right.val : Nat) : Int)) bus
  | .cmp => commitWrite state next fields.destination
      (cmpValue left right fields.immediate) bus
  | .shift => commitWrite state next fields.destination
      (shiftValue left right fields.immediate) bus

end Kagura.V1.CPU
