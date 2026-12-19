namespace Kagura.V1

/-- `W n` は幅 `n` ビットの符号なし整数 `W_n` を表す。

[共通記法「ビット列」](../../../../../specs/kagura/v1/notation.md#2-ビット列) -/
abbrev W (n : Nat) := Fin (2 ^ n)

/-- 最下位を 0 として、`x[h:l]` を除算と剰余で求める。

[共通記法「ビット列」](../../../../../specs/kagura/v1/notation.md#2-ビット列) -/
def bits {n : Nat} (x : W n) (h l : Nat) (_valid : l ≤ h ∧ h < n) : Nat :=
  x.val / (2 ^ l) % (2 ^ (h - l + 1))

/-- `x[k]` を `x[k:k]` として求める。

[共通記法「ビット列」](../../../../../specs/kagura/v1/notation.md#2-ビット列) -/
def bit {n : Nat} (x : W n) (k : Nat) (hk : k < n) : Nat :=
  bits x k k ⟨Nat.le_refl k, hk⟩

end Kagura.V1
