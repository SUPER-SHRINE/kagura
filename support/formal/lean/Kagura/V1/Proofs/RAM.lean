import Kagura.V1.RAM
import Kagura.V1.Proofs.Bus

namespace Kagura.V1
namespace RAM

variable (a : W 32) (w : Width)

/-- test RAMの容量は64 KiBである。

[Test RAM](../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram) -/
theorem size_eq : size = 2 ^ 16 := rfl

/-- RAM の領域mapは 64 KiB 内で region 0 を返し、範囲外で `none` を返す。

[Test RAM](../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram) -/
theorem regionAt_eq (address : Nat) :
    machine.regionAt address = if address < size then some 0 else none := by
  unfold Machine.regionAt
  by_cases hspace : address < 2 ^ 32
  · simp [hspace, machine]
  · have hout : ¬ address < size := by
      simp [size] at hspace ⊢
      omega
    simp [hspace, hout]

/-- RAM要求は要求範囲が 64 KiB 内に収まるときに限り受理される。

[Test RAM](../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram)
[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件) -/
theorem accept_iff_inBounds (t : Request) (state : State) :
    accept machine t state = true ↔ t.address.val + t.width.bytes ≤ size := by
  rw [accept_iff]
  unfold Request.endAddress
  constructor
  · rintro ⟨⟨regionId, hregion⟩, _, _⟩
    have hpositive : 0 < t.width.bytes := by cases t.width <;> decide
    have hlast := hregion ⟨t.width.bytes - 1, by omega⟩
    have hlastIndex : t.width.bytes - 1 + 1 = t.width.bytes := by omega
    rw [regionAt_eq, Request.byteAddress] at hlast
    split at hlast
    · simp only at *
      omega
    · cases hlast
  · intro hin
    refine ⟨⟨0, ?_⟩, ?_, ?_⟩
    · intro j
      rw [regionAt_eq, Request.byteAddress]
      have hbyte : t.address.val + j.val < size := by omega
      simp [hbyte]
    · rfl
    · have hsize : size ≤ 2 ^ 32 := by decide
      omega

/-- 範囲内要求の成功write後状態はRAM byte更新関数の結果である。

[Test RAM](../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram)
[Bus「状態遷移と原子性」](../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
theorem after_write (x : W w.bits) (state : State)
    (hin : a.val + w.bytes ≤ size) :
    after state (write machine a w x state) = writeMemory a w x state := by
  have haccept : accept machine (.write a w x) state = true := by
    apply (accept_iff_inBounds (.write a w x) state).2
    exact hin
  rw [write_accepted machine a w x state haccept]
  rfl

/-- 範囲内RAM readは現在の各byteをlittle-endianで返し、状態を保つ。

[Test RAM](../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram)
[Bus「バイト順」](../../../../../../specs/kagura/v1/bus.md#バイト順) -/
theorem read_result (state : State)
    (hin : a.val + w.bytes ≤ size) :
    read machine a w state =
      .ok (assembleBytes w (fun j => state (a.val + j.val))) state := by
  have haccept : accept machine (.read a w) state = true := by
    apply (accept_iff_inBounds (.read a w) state).2
    exact hin
  rw [read_accepted machine a w state haccept]
  rfl

/-- 成功したRAM readの応答を適用しても状態は変化しない。

[Test RAM](../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram)
[Bus「状態遷移と原子性」](../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
theorem read_preserves_state (state : State)
    (hin : a.val + w.bytes ≤ size) :
    after state (read machine a w state) = state := by
  rw [read_result a w state hin]
  rfl

/-- 範囲外のRAM要求では受理されず、RAM byte状態を更新しない。

[Test RAM](../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram)
[Bus「状態遷移と原子性」](../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
theorem rejected_after (t : Request) (state : State)
    (hout : size < t.address.val + t.width.bytes) :
    access machine t state = .fault ∧ after state (access machine t state) = state :=
  rejected_fault_preserves machine t state (Bool.eq_false_iff.mpr fun h =>
    Nat.not_le.mpr hout ((accept_iff_inBounds t state).mp h))

/-- 範囲を越えるRAM writeはfaultを返し、全状態を保つ。

[Test RAM](../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram)
[Bus「状態遷移と原子性」](../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
theorem write_outside_fault_preserves (x : W w.bits)
    (state : State) (hout : size < a.val + w.bytes) :
    write machine a w x state = .fault ∧
      after state (write machine a w x state) = state := by
  exact rejected_after (.write a w x) state hout

/-- 対象範囲外のbyteに対するwriteMemoryの値は元のbyteである。

[Test RAM](../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram)
[Bus「状態遷移と原子性」](../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
theorem writeMemory_outside (x : W w.bits)
    (state : State) (address : Nat)
    (hout : address < a.val ∨ a.val + w.bytes ≤ address) :
    writeMemory a w x state address = state address := by
  unfold writeMemory
  split
  · omega
  · rfl

/-- write対象内の第 `j` byteはlittle-endian抽出値になる。

[Test RAM](../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram)
[Bus「バイト順」](../../../../../../specs/kagura/v1/bus.md#バイト順) -/
theorem writeMemory_at_byte (x : W w.bits)
    (state : State) (j : Fin w.bytes) :
    writeMemory a w x state (a.val + j.val) = byte w x j := by
  unfold writeMemory
  have hrange : a.val ≤ a.val + j.val ∧ a.val + j.val < a.val + w.bytes := by omega
  rw [dite_eq_left hrange]
  congr 1
  apply Fin.ext
  exact Nat.add_sub_cancel_left _ _

/-- 範囲外のbyteは成功したRAM write後も値を保つ。

[Test RAM](../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram)
[Bus「状態遷移と原子性」](../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
theorem after_write_outside (x : W w.bits)
    (state : State) (hin : a.val + w.bytes ≤ size) (address : Nat)
    (hout : address < a.val ∨ a.val + w.bytes ≤ address) :
    after state (write machine a w x state) address = state address := by
  rw [after_write a w x state hin]
  exact writeMemory_outside a w x state address hout

/-- 成功した1-byte writeは対象addressだけを置き換える。

[Test RAM](../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram)
[Bus「状態遷移と原子性」](../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
theorem oneByteWrite_state (x : W 8) (state : State)
    (hin : a.val + 1 ≤ size) (address : Nat) :
    after state (write machine a .byte x state) address =
      if address = a.val then x else state address := by
  rw [after_write a .byte x state hin]
  by_cases heq : address = a.val
  · subst address
    have hw := writeMemory_at_byte a .byte x state ⟨0, by decide⟩
    have hbyte : byte .byte x ⟨0, by decide⟩ = x := Fin.ext (byte_reconstruct x)
    simpa using hw.trans hbyte
  · rw [writeMemory_outside a .byte x state address (by
      change address < a.val ∨ a.val + 1 ≤ address
      omega)]
    simp [heq]

/-- 範囲内write後の同幅readは書いた値を返す。

[Test RAM](../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram)
[Bus「バイト順」](../../../../../../specs/kagura/v1/bus.md#バイト順) -/
theorem read_after_write (x : W w.bits)
    (state : State) (hin : a.val + w.bytes ≤ size) :
    read machine a w (after state (write machine a w x state)) =
      .ok x (writeMemory a w x state) := by
  rw [after_write a w x state hin, read_result a w _ hin]
  congr 1
  change assembleBytes w
    (fun j => writeMemory a w x state (a.val + j.val)) = x
  have hbytes :
      (fun j : Fin w.bytes => writeMemory a w x state (a.val + j.val)) = byte w x := by
    funext j
    exact writeMemory_at_byte a w x state j
  rw [hbytes, assembleBytes_byte]

/-- 成功したRAM readは状態を保ち、各byteをlittle-endian値として返す。

[Test RAM](../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram)
[Bus「バイト順」](../../../../../../specs/kagura/v1/bus.md#バイト順) -/
theorem successful_read_characterization (state : State)
    (x : W w.bits) (next : State)
    (h : read machine a w state = .ok x next) :
    next = state ∧ ∀ j : Fin w.bytes, byte w x j = state (a.val + j.val) := by
  by_cases hin : a.val + w.bytes ≤ size
  · rw [read_result a w state hin] at h
    cases h
    exact ⟨rfl, fun j => byte_assembleBytes _ _ j⟩
  · have hf : read machine a w state = .fault :=
      (rejected_after (.read a w) state (Nat.lt_of_not_ge hin)).1
    rw [h] at hf
    contradiction

/-- 成功したRAM write後の各byteは要求値のlittle-endian byteに等しい。

[Test RAM](../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram)
[Bus「バイト順」](../../../../../../specs/kagura/v1/bus.md#バイト順) -/
theorem successful_write_bytes (x : W w.bits)
    (state next : State)
    (h : write machine a w x state = .ok () next) :
    ∀ j : Fin w.bytes, next (a.val + j.val) = byte w x j := by
  by_cases hin : a.val + w.bytes ≤ size
  · have eq := after_write a w x state hin
    rw [h] at eq
    change next = _ at eq
    rw [eq]
    exact writeMemory_at_byte a w x state
  · have hf := (write_outside_fault_preserves a w x state
      (Nat.lt_of_not_ge hin)).1
    rw [h] at hf
    contradiction

/-- RAMの8-bit readは指定addressにあるbyteを返す。

[Test RAM](../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram)
[Bus「バイト順」](../../../../../../specs/kagura/v1/bus.md#バイト順) -/
theorem read_byte (state : State) (hin : a.val + 1 ≤ size) :
    read machine a .byte state = .ok (state a.val) state := by
  rw [read_result a .byte state hin]
  rfl

/-- 32-bit write後の各8-bit address readはlittle-endian byteを返す。

[Test RAM](../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram)
[Bus「バイト順」](../../../../../../specs/kagura/v1/bus.md#バイト順) -/
theorem word_write_then_byte_read (x : W 32) (state : State)
    (hin : a.val + 4 ≤ size) (j : Fin 4) :
    read machine ⟨a.val + j.val, by
      have hj := j.isLt
      have hsize : size < 2 ^ 32 := by decide
      omega⟩ .byte (after state (write machine a .word x state)) =
      .ok (byte .word x j) (after state (write machine a .word x state)) := by
  rw [after_write a .word x state hin, read_byte _ _ (by dsimp; omega)]
  congr 1
  exact writeMemory_at_byte a .word x state j

/-- 4回の実際の8-bit write後、32-bit readはlittle-endian組立て値を返す。

[Test RAM](../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram)
[Bus「バイト順」](../../../../../../specs/kagura/v1/bus.md#バイト順) -/
theorem four_byte_writes_then_read (a1 a2 a3 : W 32) (bytes : Fin 4 → W 8)
    (state : State) (h1 : a1.val = a.val + 1) (h2 : a2.val = a.val + 2)
    (h3 : a3.val = a.val + 3) (hin : a.val + 4 ≤ size) :
    let s1 := after state (write machine a .byte (bytes 0) state)
    let s2 := after s1 (write machine a1 .byte (bytes 1) s1)
    let s3 := after s2 (write machine a2 .byte (bytes 2) s2)
    let s4 := after s3 (write machine a3 .byte (bytes 3) s3)
    read machine a .word s4 = .ok (assembleBytes .word bytes) s4 := by
  dsimp only
  rw [read_result a .word _ hin]
  congr 2
  funext j
  revert j
  change ∀ j : Fin 4, _
  simp (disch := omega) [Fin.forall_fin_succ, Fin.forall_fin_zero,
    oneByteWrite_state, h1, h2, h3]

end RAM
end Kagura.V1
