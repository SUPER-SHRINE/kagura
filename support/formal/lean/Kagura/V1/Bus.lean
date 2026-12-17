import Kagura.V1.Word

namespace Kagura.V1

/-- アクセス幅 `w` は 8、16、32 ビットのいずれかを表す。

[Bus「アクセス要求と応答」](../../../../../specs/kagura/v1/bus.md#アクセス要求と応答) -/
inductive Width where
  | byte
  | half
  | word
  deriving DecidableEq, Repr

namespace Width

/-- `Width` に対応するビット数 `w`。

[Bus「アクセス要求と応答」](../../../../../specs/kagura/v1/bus.md#アクセス要求と応答) -/
def bits : Width → Nat
  | .byte => 8
  | .half => 16
  | .word => 32

/-- アクセス幅 `w` に対応するバイト数 `w/8`。

[Bus「アクセス要求と応答」](../../../../../specs/kagura/v1/bus.md#アクセス要求と応答) -/
def bytes (w : Width) : Nat := w.bits / 8

end Width

/-- 幅 `w` の符号なし値を32-bit値へゼロ拡張する。

[CPU仕様 §10「load/store命令」](../../../../../specs/kagura/v1/cpu.md#10-loadstore命令)
[runnerのbus値比較](../../../../../specs/kagura/v1/conformance/runner-semantics.md#7-比較) -/
def zeroExtend {w : Width} (x : W w.bits) : W 32 :=
  ⟨x.val, Nat.lt_of_lt_of_le x.isLt (by cases w <;> decide)⟩

/-- ゼロ拡張は符号なし値の数値を保つ。

[CPU仕様 §10「load/store命令」](../../../../../specs/kagura/v1/cpu.md#10-loadstore命令)
[runnerのbus値比較](../../../../../specs/kagura/v1/conformance/runner-semantics.md#7-比較) -/
theorem zeroExtend_value {w : Width} (x : W w.bits) : (zeroExtend x).val = x.val := rfl

/-- `Read(a,w)` と `Write(a,w,x)` を表す。書き込み値 `x` の幅は `w`。

[Bus「アクセス要求と応答」](../../../../../specs/kagura/v1/bus.md#アクセス要求と応答) -/
inductive Request where
  | read (address : W 32) (width : Width)
  | write (address : W 32) (width : Width) (value : W width.bits)

namespace Request

def address : Request → W 32
  | .read a _ => a
  | .write a _ _ => a

def width : Request → Width
  | .read _ w => w
  | .write _ w _ => w

/-- 成功応答の値は読み込みでは `W_w`、書き込みでは `Unit` で表す。

[Bus「アクセス要求と応答」](../../../../../specs/kagura/v1/bus.md#アクセス要求と応答) -/
def Value : Request → Type
  | .read _ w => W w.bits
  | .write .. => Unit

/-- 要求範囲の終端 `a+w/8` は最後のバイトの次を指す。

[Bus「受理条件」](../../../../../specs/kagura/v1/bus.md#受理条件) -/
def endAddress (t : Request) : Nat := t.address.val + t.width.bytes

/-- 第 `j` バイトの整数アドレス `a+j`。

[Bus「アクセス要求と応答」](../../../../../specs/kagura/v1/bus.md#アクセス要求と応答) -/
def byteAddress (t : Request) (j : Fin t.width.bytes) : Nat := t.address.val + j.val

end Request

/-- 応答 `q` は `Ok` または `Fault`。成功時は更新後の状態を持つ。

[Bus「アクセス要求と応答」](../../../../../specs/kagura/v1/bus.md#アクセス要求と応答) -/
inductive Result (β α : Type) where
  | ok (value : α) (next : β)
  | fault

/-- `after(β,q)` は成功時に次状態、`Fault` 時に元の状態を返す。

[Bus「状態遷移と原子性」](../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
def after {β α : Type} (state : β) : Result β α → β
  | .ok _ next => next
  | .fault => state

/-- 割当て、要求全体の受理、成功時の動作を machine の仮定として受け取る。

[Bus「受理条件」](../../../../../specs/kagura/v1/bus.md#受理条件)
[Bus「状態遷移と原子性」](../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
structure Machine (β : Type) where
  /-- 32-bit byte address が属する割当て領域の識別子。未割当は `none`。 -/
  region : W 32 → Option Nat
  /-- 全 byte が同じ割当て領域に属する場合に、対象 device の存在と要求全体の受理を判定する。
  それ以外の場合、受理条件はこの値に依存しないため、任意の値を返せる。 -/
  deviceAccept : Request → β → Bool
  readSuccess : (a : W 32) → (w : Width) → β → W w.bits × β
  writeSuccess : (a : W 32) → (w : Width) → W w.bits → β → β

/-- 32-bit 空間外の整数アドレスは未割当として扱う。

[Bus「受理条件」](../../../../../specs/kagura/v1/bus.md#受理条件) -/
def Machine.regionAt {β : Type} (m : Machine β) (address : Nat) : Option Nat :=
  if h : address < 2 ^ 32 then m.region ⟨address, h⟩ else none

/-- 要求の全 byte が同じ単一の割当て領域に属することを表す。

[Bus「受理条件」](../../../../../specs/kagura/v1/bus.md#受理条件) -/
def requestInOneRegion {β : Type} (m : Machine β) (t : Request) : Prop :=
  ∃ regionId, ∀ j : Fin t.width.bytes,
    m.regionAt (t.byteAddress j) = some regionId

private def regionMatch {β : Type} (m : Machine β) (t : Request) : Bool :=
  match m.regionAt t.address.val with
  | none => false
  | some regionId =>
      decide (∀ j : Fin t.width.bytes, m.regionAt (t.byteAddress j) = some regionId)

/-- Bool の領域検査は全 byte の同一領域条件と同値である。

[Bus「受理条件」](../../../../../specs/kagura/v1/bus.md#受理条件) -/
theorem regionMatch_true_iff {β : Type} (m : Machine β) (t : Request) :
    regionMatch m t = true ↔ requestInOneRegion m t := by
  unfold regionMatch
  constructor
  · intro h
    cases hstart : m.regionAt t.address.val with
    | none => simp [hstart] at h
    | some regionId =>
        have hall : ∀ j : Fin t.width.bytes,
            m.regionAt (t.byteAddress j) = some regionId := by
          simpa [hstart] using h
        exact ⟨regionId, hall⟩
  · rintro ⟨regionId, hall⟩
    let j0 : Fin t.width.bytes := ⟨0, by cases t.width <;> decide⟩
    have hstart : m.regionAt t.address.val = some regionId := by
      simpa [Machine.regionAt, Request.byteAddress, j0] using hall j0
    rw [hstart]
    simpa using hall

/-- `accept(t,β)` は全 byte の同一領域条件と device の受理の論理積。

[Bus「受理条件」](../../../../../specs/kagura/v1/bus.md#受理条件) -/
def accept {β : Type} (m : Machine β) (t : Request) (state : β) : Bool :=
  regionMatch m t && m.deviceAccept t state

/-- `read_w(a,β)` は受理時に `Machine.readSuccess` の値と次状態を返す。

[Bus「アクセス要求と応答」](../../../../../specs/kagura/v1/bus.md#アクセス要求と応答)
[Bus「状態遷移と原子性」](../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
def read {β : Type} (m : Machine β) (a : W 32) (w : Width) (state : β) :
    Result β (W w.bits) :=
  if accept m (.read a w) state then
    let (value, next) := m.readSuccess a w state
    .ok value next
  else .fault

/-- `write_w(a,x,β)` は受理時に要求全体を一度の状態遷移として扱う。

[Bus「アクセス要求と応答」](../../../../../specs/kagura/v1/bus.md#アクセス要求と応答)
[Bus「状態遷移と原子性」](../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
def write {β : Type} (m : Machine β) (a : W 32) (w : Width) (x : W w.bits)
    (state : β) : Result β Unit :=
  if accept m (.write a w x) state then .ok () (m.writeSuccess a w x state)
  else .fault

/-- 要求 `t` に対する応答 `q` を、読み書きの種類に応じて一度求める。

[Bus「受理条件」](../../../../../specs/kagura/v1/bus.md#受理条件) -/
def access {β : Type} (m : Machine β) (t : Request) (state : β) : Result β t.Value :=
  match t with
  | .read a w => read m a w state
  | .write a w x => write m a w x state

/-- 第 `j` バイトを `byte_w(x,j) = x[8j+7:8j]` として取り出す。

[Bus「バイト順」](../../../../../specs/kagura/v1/bus.md#バイト順)
[共通記法「ビット列」](../../../../../specs/kagura/v1/notation.md#2-ビット列) -/
def byte (w : Width) (x : W w.bits) (j : Fin w.bytes) : W 8 :=
  ⟨bits x (8 * j.val + 7) (8 * j.val) (by
    constructor
    · omega
    · cases w <;> simp [Width.bytes, Width.bits] at * <;> omega), by
    have h : 8 * j.val + 7 - 8 * j.val + 1 = 8 := by omega
    simp only [bits, h]
    exact Nat.mod_lt _ (by decide)⟩

/-- アドレス順に並んだ byte を little-endian の幅 `w` 値へ組み立てる。

[Bus「バイト順」](../../../../../specs/kagura/v1/bus.md#バイト順) -/
def assembleBytes (w : Width) (bytes : Fin w.bytes → W 8) : W w.bits :=
  match w with
  | .byte =>
      ⟨(bytes ⟨0, by decide⟩).val, (bytes ⟨0, by decide⟩).isLt⟩
  | .half =>
      ⟨(bytes ⟨0, by decide⟩).val + 256 * (bytes ⟨1, by decide⟩).val, by
        simp [Width.bits]
        omega⟩
  | .word =>
      ⟨(bytes ⟨0, by decide⟩).val +
          256 * (bytes ⟨1, by decide⟩).val +
          65536 * (bytes ⟨2, by decide⟩).val +
          16777216 * (bytes ⟨3, by decide⟩).val, by
        simp [Width.bits]
        omega⟩

end Kagura.V1
