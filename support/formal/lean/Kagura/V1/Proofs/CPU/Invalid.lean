import Kagura.V1.CPU.Invalid
import Kagura.V1.Proofs.CPU.Encoding
import Kagura.V1.Proofs.CPU.Fetch

namespace Kagura.V1.CPU

section ImmediateChecks

variable (immediate : W 16)

/-- CMP即値の判定は、下位2 bitが `11` またはbit 3以上が0でない条件と一致する。

[CPU仕様 §6「不正命令」](../../../../../../../specs/kagura/v1/cpu.md#6-不正命令) -/
theorem invalidCmpImmediate_iff :
    invalidCmpImmediate immediate = true ↔
    bits immediate 1 0 (by decide) = 3 ∨ bits immediate 15 3 (by decide) ≠ 0 := by
  simp [invalidCmpImmediate]

/-- SHIFT即値の判定は、禁止modeまたはbit 13から5が0でない条件と一致する。

[CPU仕様 §6「不正命令」](../../../../../../../specs/kagura/v1/cpu.md#6-不正命令) -/
theorem invalidShiftImmediate_iff :
    invalidShiftImmediate immediate = true ↔
      bits immediate 15 14 (by decide) = 1 ∨ bits immediate 13 5 (by decide) ≠ 0 := by
  simp [invalidShiftImmediate]

/-- CMPで受理する即値は比較modeと反転bitだけを使う6値である。

[CPU仕様 §6「不正命令」](../../../../../../../specs/kagura/v1/cpu.md#6-不正命令) -/
theorem validCmpImmediate_iff :
    invalidCmpImmediate immediate = false ↔ immediate.val ∈ [0, 1, 2, 4, 5, 6] := by
  have h := immediate.isLt
  simp [invalidCmpImmediate, bits]
  omega

/-- SHIFTで受理する即値は、左・論理右・算術右のmode範囲に限られる。

[CPU仕様 §6「不正命令」](../../../../../../../specs/kagura/v1/cpu.md#6-不正命令) -/
theorem validShiftImmediate_iff :
    invalidShiftImmediate immediate = false ↔
      immediate.val < 32 ∨
        0x8000 ≤ immediate.val ∧ immediate.val < 0x8020 ∨
        0xc000 ≤ immediate.val ∧ immediate.val < 0xc020 := by
  have h := immediate.isLt
  simp [invalidShiftImmediate, bits]
  omega

end ImmediateChecks

section WordChecks

variable (word : W 32)

/-- `invalid_eq_decode` は妥当判定をopcode decodeと即値検査へ分ける補題。

[CPU仕様 §6「不正命令」](../../../../../../../specs/kagura/v1/cpu.md#6-不正命令) -/
private theorem invalid_eq_decode :
    invalid word = match decode word with
      | none => true
      | some instruction => invalidImmediate instruction := by
  cases h : decode word with
  | none => simp [invalid, decodeValid, h]
  | some instruction =>
      cases hi : invalidImmediate instruction <;> simp [invalid, decodeValid, h, hi]

/-- `invalid` は仕様のopcode集合とCMP/SHIFT即値条件による判定と同値である。

[CPU仕様 §6「不正命令」](../../../../../../../specs/kagura/v1/cpu.md#6-不正命令)
[命令encoding](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
theorem invalid_iff_spec :
    invalid word = true ↔
      ¬ opcodeSet (decodeFields word).opcode ∨
        ((decodeFields word).opcode.val = 13 ∧
          (bits (decodeFields word).immediate 1 0 (by decide) = 3 ∨
            bits (decodeFields word).immediate 15 3 (by decide) ≠ 0)) ∨
        ((decodeFields word).opcode.val = 2 ∧
          (bits (decodeFields word).immediate 15 14 (by decide) = 1 ∨
            bits (decodeFields word).immediate 13 5 (by decide) ≠ 0)) := by
  rw [invalid_eq_decode, ← decode_none_iff_not_mem word]
  cases h : decode word with
  | none => simp
  | some instruction =>
      rw [← encode_decode word instruction h]
      unfold encodeInstruction encode
      rw [decodeFields_rawPack]
      cases instruction with
      | mk mnemonic destination source1 source2 immediate =>
          cases mnemonic <;>
            simp +decide [invalidImmediate, invalidCmpImmediate, invalidShiftImmediate]

/-- 妥当decodeの成功は、同じwordへencodeされる唯一の有効命令と同値である。

[CPU仕様 §6「不正命令」](../../../../../../../specs/kagura/v1/cpu.md#6-不正命令)
[命令encoding](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
theorem decodeValid_eq_some_iff (instruction : ValidInstruction) :
    decodeValid word = some instruction ↔ encodeInstruction instruction.val = word := by
  constructor
  · intro h
    unfold decodeValid at h
    cases hdecode : decode word with
    | none => simp [hdecode] at h
    | some decoded =>
        by_cases hvalid : invalidImmediate decoded = false
        · simp [hdecode, hvalid] at h
          have hvalue : decoded = instruction.val := congrArg Subtype.val h
          rw [← hvalue]
          exact encode_decode word decoded hdecode
        · simp [hdecode, hvalid] at h
  · intro hencode
    have hword : decode word = some instruction.val := by
      rw [← hencode]
      exact decode_encodeInstruction instruction.val
    unfold decodeValid
    rw [hword]
    simp [instruction.property]

/-- `invalid` がfalseなら、妥当なdecode結果がただ1つ存在する。

[CPU仕様 §6「不正命令」](../../../../../../../specs/kagura/v1/cpu.md#6-不正命令) -/
theorem decodeValid_isSome_iff :
    (decodeValid word).isSome ↔ invalid word = false := by
  simp [invalid]

/-- 不正でないwordはちょうど1つの妥当命令へdecodeされる。

[CPU仕様 §6「不正命令」](../../../../../../../specs/kagura/v1/cpu.md#6-不正命令) -/
theorem validInstruction_exists_unique_iff :
    (∃ instruction : ValidInstruction, encodeInstruction instruction.val = word ∧
      ∀ other : ValidInstruction,
        encodeInstruction other.val = word → other = instruction) ↔
      invalid word = false := by
  simp only [← decodeValid_eq_some_iff, ← decodeValid_isSome_iff]
  cases decodeValid word <;> simp

end WordChecks

/-- 不正wordの実行は実行関数に依存せず、元状態とbusでInvalidInstruction停止する。

[CPU仕様 §6「不正命令」](../../../../../../../specs/kagura/v1/cpu.md#6-不正命令)
[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem exec_invalid {β : Type} (execute : ValidExec β) (word : W 32)
    (state : ExecState) (bus : β) (h : invalid word = true) :
    exec execute word state bus =
      .stop state.val bus (.invalidInstruction state.val.pc) := by
  unfold exec
  have hn : (decodeValid word).isNone := by
    unfold invalid at h
    exact h
  cases hdecode : decodeValid word with
  | none => rfl
  | some instruction => simp [hdecode] at hn

/-- 妥当wordの実行だけが命令実行関数へ渡される。

[CPU仕様 §6「不正命令」](../../../../../../../specs/kagura/v1/cpu.md#6-不正命令) -/
theorem exec_valid {β : Type} (execute : ValidExec β) (word : W 32)
    (state : ExecState) (bus : β) (instruction : ValidInstruction)
    (h : decodeValid word = some instruction) :
    exec execute word state bus = execute instruction state bus := by
  simp [exec, h]

/-- `exec` の停止時保持は妥当命令を受け取る実行関数の契約から従う。

[CPU仕様 §6「不正命令」](../../../../../../../specs/kagura/v1/cpu.md#6-不正命令)
[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem exec_preserves_on_stop {β : Type} (execute : ValidExec β)
    (contract : ∀ instruction state bus,
      PreservesOnStop state.val bus (execute instruction state bus)) :
    ExecPreservesOnStop (exec execute) := by
  intro word state bus
  unfold PreservesOnStop exec
  cases hdecode : decodeValid word with
  | none => exact ⟨rfl, rfl, rfl⟩
  | some instruction => exact contract instruction state bus

/-- fetch成功で不正wordを得たstepは更新後busを保つInvalidInstruction停止になる。

[CPU仕様 §6「不正命令」](../../../../../../../specs/kagura/v1/cpu.md#6-不正命令)
[CPU仕様 §5「命令fetch」](../../../../../../../specs/kagura/v1/cpu.md#5-命令fetch) -/
theorem step_fetch_invalid {β : Type} (machine : Machine β) (execute : ValidExec β)
    (initial : State) (bus fetchedBus : β) (word : W 32)
    (aligned : initial.pc.val % 4 = 0)
    (success : read machine initial.pc .word bus = .ok word fetchedBus)
    (bad : invalid word = true) :
    step machine (exec execute) initial bus =
      .stop initial fetchedBus (.invalidInstruction initial.pc) := by
  rw [step_fetch_success machine (exec execute) initial bus aligned word fetchedBus success]
  exact exec_invalid execute word ⟨initial, aligned⟩ fetchedBus bad

/-- 妥当命令を受け取る実行関数が停止時保持を満たせば、stepもfetch後busで停止時保持を満たす。

[CPU仕様 §6「不正命令」](../../../../../../../specs/kagura/v1/cpu.md#6-不正命令)
[CPU仕様 §5「命令fetch」](../../../../../../../specs/kagura/v1/cpu.md#5-命令fetch)
[CPU仕様 §4「状態遷移」](../../../../../../../specs/kagura/v1/cpu.md#4-状態遷移) -/
theorem validExec_step_preserves_on_stop {β : Type} (machine : Machine β)
    (execute : ValidExec β)
    (contract : ∀ instruction state bus,
      PreservesOnStop state.val bus (execute instruction state bus)) :
    StepPreservesOnStop (step machine (exec execute)) (postFetch machine) := by
  apply step_preserves_on_stop
  exact exec_preserves_on_stop execute contract

/-- 命令wordの例ではCMP反転指定を受理し、予約bitを拒否する。

[CPU仕様 §6「不正命令」](../../../../../../../specs/kagura/v1/cpu.md#6-不正命令)
[CPU仕様 §2「命令encoding」](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
example : invalid (0xD3120004 : W 32) = false ∧ invalid (0xD3120008 : W 32) = true := by
  decide

/-- SHIFTの各mode例を受理し、禁止modeと予約bitを拒否する。

[CPU仕様 §6「不正命令」](../../../../../../../specs/kagura/v1/cpu.md#6-不正命令)
[CPU仕様 §2「命令encoding」](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
example :
    invalid (0x2300801F : W 32) = false ∧
    invalid (0x2300C01F : W 32) = false ∧
    invalid (0x23004000 : W 32) = true ∧
    invalid (0x23000020 : W 32) = true := by
  decide

/-- §2では構造上decodeできるCMP即値でも、§6の判定では不正となる例。

[CPU仕様 §6「不正命令」](../../../../../../../specs/kagura/v1/cpu.md#6-不正命令)
[CPU仕様 §2「命令encoding」](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
example :
    (decode (0xD3120003 : W 32)).isSome = true ∧
    invalid (0xD3120003 : W 32) = true := by
  decide

/-- opcode 6のwordは、実行関数に関係なく元の状態とbusを保って停止する。

[CPU仕様 §6「不正命令」](../../../../../../../specs/kagura/v1/cpu.md#6-不正命令)
[CPU仕様 §2「命令encoding」](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
example {β : Type} (execute : ValidExec β) (state : ExecState) (bus : β) :
    exec execute (0x63120000 : W 32) state bus =
      .stop state.val bus (.invalidInstruction state.val.pc) := by
  rfl

end Kagura.V1.CPU
