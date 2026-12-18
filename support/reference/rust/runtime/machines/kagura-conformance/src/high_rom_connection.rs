use crate::HIGH_ROM_SIZE;
use high_test_rom::HighTestRom;
use kagura::{BusFault, Device};
use std::any::Any;

#[derive(Default)]
pub(super) struct HighRomConnection {
    pub(super) rom: HighTestRom,
}

fn crosses_address_ceiling(addr: u32, size: u32) -> bool {
    // Let the connection accept these requests so only the bus can reject the overflow.
    addr < HIGH_ROM_SIZE && size > HIGH_ROM_SIZE - addr
}

impl Device for HighRomConnection {
    fn as_any(&self) -> &dyn Any {
        self
    }
    fn as_any_mut(&mut self) -> &mut dyn Any {
        self
    }
    fn read8(&mut self, addr: u32) -> Result<u8, BusFault> {
        self.rom.read8(addr)
    }
    fn read16(&mut self, addr: u32) -> Result<u16, BusFault> {
        if crosses_address_ceiling(addr, 2) {
            return Ok(0);
        }
        self.rom.read16(addr)
    }
    fn read32(&mut self, addr: u32) -> Result<u32, BusFault> {
        if crosses_address_ceiling(addr, 4) {
            return Ok(0);
        }
        self.rom.read32(addr)
    }
    fn write8(&mut self, addr: u32, value: u8) -> Result<(), BusFault> {
        self.rom.write8(addr, value)
    }
    fn write16(&mut self, addr: u32, value: u16) -> Result<(), BusFault> {
        if crosses_address_ceiling(addr, 2) {
            return Ok(());
        }
        self.rom.write16(addr, value)
    }
    fn write32(&mut self, addr: u32, value: u32) -> Result<(), BusFault> {
        if crosses_address_ceiling(addr, 4) {
            return Ok(());
        }
        self.rom.write32(addr, value)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn connection_accepts_overflow_without_touching_rom() {
        let mut connection = HighRomConnection::default();
        connection.rom.set_word(0x1122_3344);

        assert_eq!(connection.read32(0), Ok(0x1122_3344));
        assert_eq!(connection.read16(2), Err(BusFault));
        assert_eq!(connection.write32(0, 0), Err(BusFault));
        assert_eq!(connection.read8(3), Err(BusFault));
        assert_eq!(connection.read16(3), Ok(0));
        assert_eq!(connection.write16(3, 0xffff), Ok(()));
        assert_eq!(connection.read32(2), Ok(0));
        assert_eq!(connection.write32(2, 0xffff_ffff), Ok(()));
        assert_eq!(connection.read32(4), Err(BusFault));
        assert_eq!(connection.write32(4, 0), Err(BusFault));
        assert_eq!(connection.rom.word(), 0x1122_3344);
    }
}
