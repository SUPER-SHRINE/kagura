import Kagura.V1.CPU.ALU
import Kagura.V1.CPU.Memory
import Kagura.V1.CPU.Jump
import Kagura.V1.CPU.Invalid

namespace Kagura.V1.CPU

/-- `executeValid` は妥当な12命令を対応するALU、memory、jump規則へ振り分ける。

[CPU仕様 §7–§11](../../../../../../specs/kagura/v1/cpu.md#7-算術命令) -/
def executeValid {β : Type} (machine : Machine β) : ValidExec β :=
  fun instruction state bus =>
    let fields := instruction.val
    match fields.mnemonic with
    | .add => aluExec .add fields state bus
    | .nand => aluExec .nand fields state bus
    | .shift => aluExec .shift fields state bus
    | .mul => aluExec .mul fields state bus
    | .ldb => memoryExec machine .load .byte fields state bus
    | .ldh => memoryExec machine .load .half fields state bus
    | .ldw => memoryExec machine .load .word fields state bus
    | .stb => memoryExec machine .store .byte fields state bus
    | .sth => memoryExec machine .store .half fields state bus
    | .stw => memoryExec machine .store .word fields state bus
    | .jz => jumpExec fields state bus
    | .cmp => aluExec .cmp fields state bus

/-- `cpuExec` は不正命令停止を含むCPUのfetch済みword実行関数。

[CPU仕様 §4「状態遷移」](../../../../../../specs/kagura/v1/cpu.md#4-状態遷移)
[CPU仕様 §6「不正命令」](../../../../../../specs/kagura/v1/cpu.md#6-不正命令) -/
def cpuExec {β : Type} (machine : Machine β) : Exec β :=
  exec (executeValid machine)

/-- `cpuStep` はfetchを含む任意状態からの1命令試行。

[CPU仕様 §5「命令fetch」](../../../../../../specs/kagura/v1/cpu.md#5-命令fetch) -/
def cpuStep {β : Type} (machine : Machine β) : Step β :=
  step machine (cpuExec machine)

/-- `runFromReset` はreset状態からn回目の試行開始状態を求める。

[CPU仕様 §12「初期化と実行列」](../../../../../../specs/kagura/v1/cpu.md#12-初期化と実行列) -/
def runFromReset {β : Type} (machine : Machine β) (initialBus : β)
    (keepGoing : Nat → State → β → Bool) : Nat → Option (State × β)
  | 0 => some (resetState, initialBus)
  | n + 1 =>
      match runFromReset machine initialBus keepGoing n with
      | none => none
      | some (initial, bus) =>
          match cpuStep machine initial bus with
          | .stop _ _ _ => none
          | .run next nextBus =>
              if keepGoing n next nextBus then some (next, nextBus) else none

/-- `attemptAt` は指定indexのCPU状態から次の命令試行結果を返す。

[CPU仕様 §12「初期化と実行列」](../../../../../../specs/kagura/v1/cpu.md#12-初期化と実行列) -/
def attemptAt {β : Type} (machine : Machine β) (initialBus : β)
    (keepGoing : Nat → State → β → Bool) (index : Nat) : Option (ExecutionResult β) :=
  (runFromReset machine initialBus keepGoing index).map fun (state, bus) =>
    cpuStep machine state bus

end Kagura.V1.CPU
