use kagura::{BusFault, Device};
use std::{any::Any, cell::RefCell, ops::Range, rc::Rc};

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct ProbeState {
    pub data0: u32,
    pub data1: u32,
    pub remaining_reads: u32,
    pub write_count: u32,
}

struct TestProbe {
    bytes: [u8; 8],
    remaining_reads: u32,
    write_count: u32,
}

pub(super) struct ProbeConnection {
    probe: Rc<RefCell<TestProbe>>,
    offset: u32,
}

impl ProbeConnection {
    pub(super) fn pair() -> (Self, Self) {
        let probe = Rc::new(RefCell::new(TestProbe {
            bytes: [0; 8],
            remaining_reads: 8,
            write_count: 0,
        }));
        (
            Self {
                probe: Rc::clone(&probe),
                offset: 0,
            },
            Self { probe, offset: 4 },
        )
    }

    pub(super) fn snapshot(&self) -> ProbeState {
        let probe = self.probe.borrow();
        let (data0, data1) = probe.bytes.split_at(4);
        ProbeState {
            data0: u32::from_le_bytes(data0.try_into().unwrap()),
            data1: u32::from_le_bytes(data1.try_into().unwrap()),
            remaining_reads: probe.remaining_reads,
            write_count: probe.write_count,
        }
    }

    pub(super) fn restore(&mut self, state: ProbeState) {
        let mut probe = self.probe.borrow_mut();
        probe.bytes[..4].copy_from_slice(&state.data0.to_le_bytes());
        probe.bytes[4..].copy_from_slice(&state.data1.to_le_bytes());
        probe.remaining_reads = state.remaining_reads;
        probe.write_count = state.write_count;
    }

    fn range(&self, addr: u32, size: usize) -> Result<Range<usize>, BusFault> {
        // This connection uses the Probe's entire range. The bus checks each mapping.
        let start = u64::from(self.offset) + u64::from(addr);
        let end = start + size as u64;
        if end > 8 {
            return Err(BusFault);
        }
        Ok(start as usize..end as usize)
    }

    fn read<const N: usize>(&mut self, addr: u32) -> Result<[u8; N], BusFault> {
        let range = self.range(addr, N)?;
        let mut probe = self.probe.borrow_mut();
        if probe.remaining_reads == 0 {
            return Err(BusFault);
        }
        let mut value = [0; N];
        value.copy_from_slice(&probe.bytes[range]);
        probe.remaining_reads -= 1;
        Ok(value)
    }

    fn write(&mut self, addr: u32, value: &[u8]) -> Result<(), BusFault> {
        let range = self.range(addr, value.len())?;
        let mut probe = self.probe.borrow_mut();
        probe.bytes[range].copy_from_slice(value);
        probe.write_count = probe.write_count.wrapping_add(1);
        Ok(())
    }
}

impl Device for ProbeConnection {
    fn as_any(&self) -> &dyn Any {
        self
    }
    fn as_any_mut(&mut self) -> &mut dyn Any {
        self
    }
    fn read8(&mut self, addr: u32) -> Result<u8, BusFault> {
        self.read(addr).map(u8::from_le_bytes)
    }
    fn read16(&mut self, addr: u32) -> Result<u16, BusFault> {
        self.read(addr).map(u16::from_le_bytes)
    }
    fn read32(&mut self, addr: u32) -> Result<u32, BusFault> {
        self.read(addr).map(u32::from_le_bytes)
    }
    fn write8(&mut self, addr: u32, value: u8) -> Result<(), BusFault> {
        self.write(addr, &value.to_le_bytes())
    }
    fn write16(&mut self, addr: u32, value: u16) -> Result<(), BusFault> {
        self.write(addr, &value.to_le_bytes())
    }
    fn write32(&mut self, addr: u32, value: u32) -> Result<(), BusFault> {
        self.write(addr, &value.to_le_bytes())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn raw_connection_can_cross_probe_regions_as_one_access() {
        let (mut a, mut b) = ProbeConnection::pair();
        a.restore(ProbeState {
            data0: 0x4433_2211,
            data1: 0x8877_6655,
            remaining_reads: 2,
            write_count: u32::MAX,
        });

        assert_eq!(b.read32(1), Err(BusFault));
        assert_eq!(a.read32(2), Ok(0x6655_4433));
        assert_eq!(b.read16(1), Ok(0x7766));
        assert_eq!(a.read8(0), Err(BusFault));
        assert_eq!(b.write16(3, 0xffff), Err(BusFault));
        assert_eq!(a.write32(2, 0xdead_beef), Ok(()));
        assert_eq!(
            b.snapshot(),
            ProbeState {
                data0: 0xbeef_2211,
                data1: 0x8877_dead,
                remaining_reads: 0,
                write_count: 0,
            }
        );
        assert_eq!(a.write32(2, 0xdead_beef), Ok(()));
        assert_eq!(a.snapshot().write_count, 1);
    }
}
