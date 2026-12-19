import Kagura.V1.RAM
import Kagura.V1.Conformance.Probe
import Kagura.V1.Conformance.Reporter
import Kagura.V1.Conformance.HighROM

namespace Kagura.V1.Conformance

/-- 適合試験caseごとに独立したRAMとdeviceの合成state。

[machine「device状態」](../../../../../../specs/kagura/v1/conformance/machine.md#6-device状態)
[runnerのsetup順序](../../../../../../specs/kagura/v1/conformance/runner-semantics.md#4-setup順序) -/
structure State where
  ram : RAM.State
  reporter : Reporter.State
  probe : Probe.State
  highRom : HighROM.State

/-- RAMをzero fillし、3 deviceをresetしたmachine state。

[Test RAM](../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram)
[High Test ROM](../../../../../../specs/kagura/v1/conformance/machine.md#4-high-test-rom)
[Test Reporter](../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter)
[Test Probe](../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe) -/
def reset : State :=
  ⟨fun _ => 0, Reporter.reset, Probe.reset, HighROM.reset⟩

/-- address mapの各割当てに異なるregion IDを与える。ProbeのA/Bも分ける。

[address map](../../../../../../specs/kagura/v1/conformance/machine.md#2-address-map)
[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件) -/
def region (address : W 32) : Option Nat :=
  if address.val < 0x00010000 then some 0
  else if 0xFFFFF000 ≤ address.val && address.val < 0xFFFFF010 then some 1
  else if 0xFFFFFFF4 ≤ address.val && address.val < 0xFFFFFFF8 then some 2
  else if 0xFFFFFFF8 ≤ address.val && address.val < 0xFFFFFFFC then some 3
  else if 0xFFFFFFFC ≤ address.val then some 4
  else none

/-- 固定Test RAMとdevice mapをBus machineとして合成する。

[address map](../../../../../../specs/kagura/v1/conformance/machine.md#2-address-map)
[Test RAM](../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram)
[High Test ROM](../../../../../../specs/kagura/v1/conformance/machine.md#4-high-test-rom)
[Test Reporter](../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter)
[Test Probe](../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件) -/
def machine : Machine State where
  region := region
  deviceAccept := fun request state =>
    match region request.address with
    | some 0 => request.endAddress ≤ RAM.size
    | some 1 => Reporter.deviceAccept request state.reporter
    | some 2 | some 3 => Probe.deviceAccept request state.probe
    | some 4 => HighROM.deviceAccept request state.highRom
    | _ => false
  readSuccess := fun address width state =>
    match region address with
    | some 0 =>
      let (value, next) := RAM.machine.readSuccess address width state.ram
      (value, { state with ram := next })
    | some 1 => (0, state)
    | some 2 | some 3 =>
      let (value, next) := Probe.readSuccess address width state.probe
      (value, { state with probe := next })
    | some 4 =>
      let (value, next) := HighROM.readSuccess address width state.highRom
      (value, { state with highRom := next })
    | _ => (0, state)
  writeSuccess := fun address width value state =>
    match region address with
    | some 0 =>
      { state with ram := RAM.machine.writeSuccess address width value state.ram }
    | some 1 =>
      { state with reporter := Reporter.writeSuccess address width value state.reporter }
    | some 2 | some 3 =>
      { state with probe := Probe.writeSuccess address width value state.probe }
    | some 4 =>
      { state with highRom := HighROM.writeSuccess address width value state.highRom }
    | _ => state

/-- 試験用接続の応答。Probe A/Bを1 deviceとして処理し、High ROM上限超過をモデル化する。

[Test Probeの試験用接続](../../../../../../specs/kagura/v1/conformance/machine.md#test-probeの試験用接続)
[High Test ROMの試験用接続](../../../../../../specs/kagura/v1/conformance/machine.md#high-test-romの試験用接続)
[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件)
[runnerのBus case実行](../../../../../../specs/kagura/v1/conformance/runner-semantics.md#11-bus-caseの実行) -/
def connectedAccess (request : Request) (state : State) : Result State request.Value :=
  if machine.deviceAccept request state then
    match request with
    | .read address width =>
        let (value, next) := machine.readSuccess address width state
        .ok value next
    | .write address width value =>
        .ok () (machine.writeSuccess address width value state)
  else .fault

end Kagura.V1.Conformance
