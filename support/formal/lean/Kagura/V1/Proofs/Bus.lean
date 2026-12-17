import Kagura.V1.Bus

namespace Kagura.V1

variable {β : Type} (m : Machine β)

/-! ## 受理条件とアドレス範囲 -/

/-- 要求内の各byte addressは先頭addressと位置の和である。

[Bus「アクセス要求と応答」](../../../../../../specs/kagura/v1/bus.md#アクセス要求と応答) -/
theorem byteAddress_spec (t : Request) (j : Fin t.width.bytes) :
    t.byteAddress j = t.address.val + j.val := rfl

/-- 要求終端は先頭アドレスにバイト数を整数として加えた値で、最終バイトの次のアドレスを表す。

[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件) -/
theorem endAddress_spec (t : Request) :
    t.endAddress = t.address.val + t.width.bits / 8 := rfl

/-- 32-bit範囲内で整数アドレスを引くと、割当て領域の識別子がそのまま得られる。

[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件) -/
theorem regionAt_word (a : W 32) : m.regionAt a.val = m.region a := by
  simp [Machine.regionAt, a.isLt]

/-- 同じ割当て領域の最終byte addressが上限未満なので、要求終端は上限以下になる。

[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件) -/
theorem requestInOneRegion_end_bound (t : Request)
    (h : requestInOneRegion m t) : t.endAddress ≤ 2 ^ 32 := by
  obtain ⟨_, hbytes⟩ := h
  have hpositive : 0 < t.width.bytes := by cases t.width <;> decide
  have hlast := hbytes ⟨t.width.bytes - 1, by omega⟩
  unfold Machine.regionAt Request.byteAddress at hlast
  unfold Request.endAddress
  split at hlast
  · rename_i hlimit
    change t.address.val + (t.width.bytes - 1) < 2 ^ 32 at hlimit
    omega
  · contradiction

/-- 全バイトが同じ領域IDを持ち、かつデバイスが要求を受理することが、Busの受理の必要十分条件である。
同一領域条件から導かれる終端上限も結論に含める。

[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件) -/
theorem accept_iff (t : Request) (s : β) :
    accept m t s = true ↔
      (∃ r : Nat, ∀ j : Fin t.width.bytes, m.regionAt (t.byteAddress j) = some r) ∧
        m.deviceAccept t s = true ∧ t.endAddress ≤ 2 ^ 32 := by
  simp only [accept, Bool.and_eq_true, regionMatch_true_iff]
  exact ⟨fun ⟨hr, hd⟩ => ⟨hr, hd, requestInOneRegion_end_bound m t hr⟩,
    fun ⟨hr, hd, _⟩ => ⟨hr, hd⟩⟩

/-- 終端が `2^32` を超える要求は受理しない。

[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件) -/
theorem reject_outside (t : Request) (s : β)
    (h : 2 ^ 32 < t.endAddress) : accept m t s = false := by
  exact Bool.eq_false_iff.mpr fun ha => Nat.not_le.mpr h ((accept_iff m t s).mp ha).2.2

/-- 要求が受理されると、各 byte の整数アドレス `a+j` は `2^32` 未満になる。

[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件)
[Bus「アクセス要求と応答」](../../../../../../specs/kagura/v1/bus.md#アクセス要求と応答) -/
theorem accepted_byteAddress_lt (t : Request) (s : β)
    (h : accept m t s = true) (j : Fin t.width.bytes) :
    t.byteAddress j < 2 ^ 32 := by
  have ⟨_, _, hb⟩ := (accept_iff m t s).mp h
  have hj := j.isLt
  unfold Request.byteAddress Request.endAddress at *
  omega

/-- 終端が `2^32` に一致するとき、受理は割当てと device の条件で決まる。

[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件) -/
theorem accept_at_limit (t : Request) (s : β)
    (h : t.endAddress = 2 ^ 32) :
    accept m t s = true ↔
      requestInOneRegion m t ∧ m.deviceAccept t s = true := by
  constructor
  · intro ha
    rcases (accept_iff m t s).mp ha with ⟨hr, hd, _⟩
    exact ⟨hr, hd⟩
  · rintro ⟨hr, hd⟩
    apply (accept_iff m t s).mpr
    exact ⟨hr, hd, by omega⟩

/-- 要求内のbyteが未割当なら、その要求を受理しない。

[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件) -/
theorem missing_byte_rejected (t : Request) (s : β)
    (j : Fin t.width.bytes)
    (h : m.regionAt (t.byteAddress j) = none) :
    accept m t s = false := by
  cases ha : accept m t s with
  | false => rfl
  | true =>
      rcases (accept_iff m t s).mp ha with ⟨⟨regionId, hall⟩, _, _⟩
      have hj := hall j
      simp [h] at hj

/-- 要求内の異なる2領域をまたぐ要求は受理しない。

[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件) -/
theorem distinct_regions_rejected (t : Request) (s : β)
    (j k : Fin t.width.bytes) (region₁ region₂ : Nat)
    (hj : m.regionAt (t.byteAddress j) = some region₁)
    (hk : m.regionAt (t.byteAddress k) = some region₂)
    (hne : region₁ ≠ region₂) :
    accept m t s = false := by
  cases ha : accept m t s with
  | false => rfl
  | true =>
      rcases (accept_iff m t s).mp ha with ⟨⟨regionId, hall⟩, _, _⟩
      have h₁ : some region₁ = some regionId := hj.symm.trans (hall j)
      have h₂ : some regionId = some region₂ := (hall k).symm.trans hk
      exact False.elim (hne (Option.some.inj (h₁.trans h₂)))

/-! ## 応答と状態遷移 -/

/-- 読み込み要求の応答は任意の machine で `read` と一致する。

[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件) -/
theorem access_read (a : W 32) (w : Width) (s : β) :
    access m (.read a w) s = read m a w s := rfl

/-- 書き込み要求の応答は任意の machine で `write` と一致する。

[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件) -/
theorem access_write (a : W 32) (w : Width) (x : W w.bits) (s : β) :
    access m (.write a w x) s = write m a w x s := rfl

/-- 成功応答を適用すると、`after` は読み書きのどちらでも応答に含まれる次状態 `β'` を返す。

[Bus「状態遷移と原子性」](../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
theorem after_ok {α : Type} (s next : β) (x : α) :
    after s (.ok x next) = next := rfl

/-- 読み書きのどちらでも、`q = Fault` と `¬accept(t, β)` は同値である。

[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件) -/
theorem access_fault_iff (t : Request) (s : β) :
    access m t s = .fault ↔ accept m t s = false := by
  cases t with
  | read a w =>
    cases h : accept m (.read a w) s <;> simp [access, read, h] <;> rfl
  | write a w x =>
    cases h : accept m (.write a w x) s <;> simp [access, write, h] <;> rfl

/-- 応答 `q` が `Fault` なら、`after(β,q)` は元の状態 `β` を返す。

[Bus「状態遷移と原子性」](../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
theorem fault_preserves {α : Type} (s : β) (q : Result β α)
    (h : q = .fault) : after s q = s := by
  rw [h]
  rfl

/-- 要求を受理しないとき、応答を適用しても bus 状態は変わらない。

[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件)
[Bus「状態遷移と原子性」](../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
theorem access_rejected_after (t : Request) (s : β)
    (h : accept m t s = false) : after s (access m t s) = s :=
  fault_preserves s _ ((access_fault_iff m t s).mpr h)

/-- 受理されない要求は `Fault` を返し、応答適用後も元の bus 状態を保つ。

[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件)
[Bus「状態遷移と原子性」](../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
theorem rejected_fault_preserves (t : Request) (s : β)
    (h : accept m t s = false) : access m t s = .fault ∧ after s (access m t s) = s :=
  ⟨(access_fault_iff m t s).mpr h, access_rejected_after m t s h⟩

/-- 未割当byteを含む要求は fault となり、応答適用後も状態を保つ。

[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件)
[Bus「状態遷移と原子性」](../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
theorem missing_byte_fault_preserves (t : Request)
    (s : β) (j : Fin t.width.bytes)
    (h : m.regionAt (t.byteAddress j) = none) :
    access m t s = .fault ∧ after s (access m t s) = s :=
  rejected_fault_preserves m t s (missing_byte_rejected m t s j h)

/-- 異なる割当て領域をまたぐ要求は fault となり、応答適用後も状態を保つ。

[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件)
[Bus「状態遷移と原子性」](../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
theorem distinct_regions_fault_preserves (t : Request)
    (s : β) (j k : Fin t.width.bytes) (region₁ region₂ : Nat)
    (hj : m.regionAt (t.byteAddress j) = some region₁)
    (hk : m.regionAt (t.byteAddress k) = some region₂)
    (hne : region₁ ≠ region₂) :
    access m t s = .fault ∧ after s (access m t s) = s :=
  rejected_fault_preserves m t s (distinct_regions_rejected m t s j k region₁ region₂ hj hk hne)

/-- 読み込みが受理されたとき、応答は machine が与える値と次状態を含む `Ok` になる。

[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件) -/
theorem read_accepted (a : W 32) (w : Width) (s : β)
    (h : accept m (.read a w) s = true) :
    read m a w s = .ok (m.readSuccess a w s).1 (m.readSuccess a w s).2 := by
  simp [read, h]

/-- 書き込みが受理されたとき、応答は要求全体に対する machine の次状態を含む `Ok` になる。

[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件) -/
theorem write_accepted (a : W 32) (w : Width)
    (x : W w.bits) (s : β) (h : accept m (.write a w x) s = true) :
    write m a w x s = .ok () (m.writeSuccess a w x s) := by
  simp [write, h]

/-- 読み込みの終端が上限を超えると、応答は `Fault` となり、適用後も状態は変わらない。

[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件)
[Bus「状態遷移と原子性」](../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
theorem read_outside (a : W 32) (w : Width) (s : β)
    (h : 2 ^ 32 < a.val + w.bytes) :
    read m a w s = .fault ∧ after s (read m a w s) = s :=
  rejected_fault_preserves m (.read a w) s (reject_outside m _ s h)

/-- 書き込みの終端が上限を超えると、応答は `Fault` となり、適用後も状態は変わらない。

[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件)
[Bus「状態遷移と原子性」](../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
theorem write_outside (a : W 32) (w : Width)
    (x : W w.bits) (s : β) (h : 2 ^ 32 < a.val + w.bytes) :
    write m a w x s = .fault ∧ after s (write m a w x s) = s :=
  rejected_fault_preserves m (.write a w x) s (reject_outside m _ s h)

/-! ## バイト順 -/

/-- 範囲内の `j` について、第 `j` byte は `x[8j+7:8j]` を除算と剰余で求めた値になる。

[Bus「バイト順」](../../../../../../specs/kagura/v1/bus.md#バイト順)
[共通記法「ビット列」](../../../../../../specs/kagura/v1/notation.md#2-ビット列) -/
theorem byte_bits (w : Width) (x : W w.bits) (j : Fin w.bytes) :
    (byte w x j).val = x.val / 2 ^ (8 * j.val) % 2 ^ 8 := by
  simp [byte, bits]

/-! ## 境界とバイト順の計算例 -/

-- `0x12345678` は little-endian のアドレス順で `0x78, 0x56, 0x34, 0x12` になる。
-- [Bus「バイト順」](../../../../../../specs/kagura/v1/bus.md#バイト順)
example : (byte .word (0x12345678 : W 32) ⟨0, by decide⟩).val = 0x78 := by decide
example : (byte .word (0x12345678 : W 32) ⟨1, by decide⟩).val = 0x56 := by decide
example : (byte .word (0x12345678 : W 32) ⟨2, by decide⟩).val = 0x34 := by decide
example : (byte .word (0x12345678 : W 32) ⟨3, by decide⟩).val = 0x12 := by decide
-- 上限ちょうどの受理は条件次第で、超過時は状態を保つ。
-- [Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件)
-- [Bus「状態遷移と原子性」](../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性)
example (s : β) :
    accept m (.read (0xFFFFFFFC : W 32) .word) s = true ↔
      requestInOneRegion m (.read (0xFFFFFFFC : W 32) .word) ∧
        m.deviceAccept (.read (0xFFFFFFFC : W 32) .word) s = true :=
  accept_at_limit m _ s (by decide)

example (s : β) :
    read m (0xFFFFFFFE : W 32) .word s = .fault ∧
      after s (read m (0xFFFFFFFE : W 32) .word s) = s :=
  read_outside m _ _ s (by decide)

example (s : β) (x : W Width.half.bits) :
    write m (0xFFFFFFFF : W 32) .half x s = .fault ∧
      after s (write m (0xFFFFFFFF : W 32) .half x s) = s :=
  write_outside m _ _ x s (by decide)

/-! ## 割当て領域の回帰例 -/

-- device が要求全体を受理しても、先頭byteだけ割り当てた16-bit read/writeは fault する。
-- [Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件)
private def probe (region : W 32 → Option Nat) : Machine Nat where
  region := region
  deviceAccept := fun _ _ => true
  readSuccess := fun _ _ state => (0, state + 1)
  writeSuccess := fun _ _ _ state => state + 1

private def oneByteRegion : W 32 → Option Nat :=
  fun a => if a.val = 0 then some 0 else none

example :
    access (probe oneByteRegion) (.read (0 : W 32) .half) 7 = .fault ∧
      after 7 (access (probe oneByteRegion) (.read (0 : W 32) .half) 7) = 7 := by
  apply missing_byte_fault_preserves (probe oneByteRegion) _ 7 ⟨1, by decide⟩
  decide

example :
    access (probe oneByteRegion) (.write (0 : W 32) .half (0xABCD : W 16)) 7 = .fault ∧
      after 7 (access (probe oneByteRegion)
        (.write (0 : W 32) .half (0xABCD : W 16)) 7) = 7 := by
  apply missing_byte_fault_preserves (probe oneByteRegion) _ 7 ⟨1, by decide⟩
  decide

-- 任意のバス状態の型で、割当て・受理判定・read/writeの成功時の動作を独立に指定できる。
-- [Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件)
-- [Bus「状態遷移と原子性」](../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性)
example {β : Type} (region : W 32 → Option Nat)
    (p : Request → β → Bool)
    (rd : W 32 → (w : Width) → β → W w.bits × β)
    (wr : W 32 → (w : Width) → W w.bits → β → β) :
    ∃ m : Machine β, m.region = region ∧ m.deviceAccept = p ∧
      m.readSuccess = rd ∧ m.writeSuccess = wr :=
  ⟨{ region, deviceAccept := p, readSuccess := rd,
     writeSuccess := wr }, rfl, rfl, rfl, rfl⟩

-- 同じ device が受理しても、隣接した別領域をまたぐ16-bit read/writeは fault する。
-- [Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件)
private def adjacentRegions : W 32 → Option Nat :=
  fun a => if a.val = 0 then some 0 else if a.val = 1 then some 1 else none

example :
    access (probe adjacentRegions) (.read (0 : W 32) .half) 7 = .fault ∧
      after 7 (access (probe adjacentRegions) (.read (0 : W 32) .half) 7) = 7 := by
  apply distinct_regions_fault_preserves (probe adjacentRegions) _ 7
      ⟨0, by decide⟩ ⟨1, by decide⟩ 0 1
  · decide
  · decide
  · decide

example :
    access (probe adjacentRegions) (.write (0 : W 32) .half (0xABCD : W 16)) 7 = .fault ∧
      after 7 (access (probe adjacentRegions)
        (.write (0 : W 32) .half (0xABCD : W 16)) 7) = 7 := by
  apply distinct_regions_fault_preserves (probe adjacentRegions) _ 7
      ⟨0, by decide⟩ ⟨1, by decide⟩ 0 1
  · decide
  · decide
  · decide

-- 末尾4 byteを1領域に割り当てると、32-bit要求はちょうど上限で終わる。
-- [Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件)
private def finalWordMachine : Machine Unit where
  region := fun a => if 4294967292 ≤ a.val then some 0 else none
  deviceAccept := fun _ _ => true
  readSuccess := fun _ _ _ => (0, ())
  writeSuccess := fun _ _ _ _ => ()

example :
    accept finalWordMachine (.read (0xFFFFFFFC : W 32) .word) () = true := by
  decide

/-! ## バイトからの再構成 -/

/-- 8ビット値は第 0 byte に等しい。

[Bus「バイト順」](../../../../../../specs/kagura/v1/bus.md#バイト順) -/
theorem byte_reconstruct (x : W 8) :
    (byte .byte x ⟨0, by decide⟩).val = x.val := by
  change x.val / 1 % 256 = x.val
  have hx := x.isLt
  change x.val < 256 at hx
  omega

/-- 2バイトをアドレス順に `1, 2^8` 倍して足すと、元の16ビット値になる。

[Bus「バイト順」](../../../../../../specs/kagura/v1/bus.md#バイト順) -/
theorem half_reconstruct (x : W 16) :
    (byte .half x ⟨0, by decide⟩).val +
      256 * (byte .half x ⟨1, by decide⟩).val = x.val := by
  change x.val / 1 % 256 + 256 * (x.val / 256 % 256) = x.val
  have hx := x.isLt
  change x.val < 65536 at hx
  omega

/-- 4バイトをアドレス順に `1, 2^8, 2^16, 2^24` 倍して足すと、元の32ビット値になる。

[Bus「バイト順」](../../../../../../specs/kagura/v1/bus.md#バイト順) -/
theorem word_reconstruct (x : W 32) :
    (byte .word x ⟨0, by decide⟩).val +
      256 * (byte .word x ⟨1, by decide⟩).val +
      65536 * (byte .word x ⟨2, by decide⟩).val +
      16777216 * (byte .word x ⟨3, by decide⟩).val = x.val := by
  change x.val / 1 % 256 + 256 * (x.val / 256 % 256) +
    65536 * (x.val / 65536 % 256) + 16777216 * (x.val / 16777216 % 256) = x.val
  have hx := x.isLt
  change x.val < 4294967296 at hx
  omega

/-- 任意の indexed byte 列を組み立てた値から各 byte を取り出すと元に戻る。

[Bus「バイト順」](../../../../../../specs/kagura/v1/bus.md#バイト順) -/
theorem byte_assembleBytes (w : Width) (bytes : Fin w.bytes → W 8)
    (j : Fin w.bytes) : byte w (assembleBytes w bytes) j = bytes j := by
  revert j
  cases w <;>
    simp [Width.bytes, Width.bits, Fin.forall_fin_succ, Fin.forall_fin_zero,
      Fin.ext_iff, byte, bits, assembleBytes] <;> omega

/-- 任意の幅でbyte抽出後に組み立てると元の値に戻る。

[Bus「バイト順」](../../../../../../specs/kagura/v1/bus.md#バイト順) -/
theorem assembleBytes_byte (w : Width) (x : W w.bits) :
    assembleBytes w (byte w x) = x := by
  cases w with
  | byte => exact Fin.ext (byte_reconstruct x)
  | half => exact Fin.ext (half_reconstruct x)
  | word => exact Fin.ext (word_reconstruct x)

end Kagura.V1
