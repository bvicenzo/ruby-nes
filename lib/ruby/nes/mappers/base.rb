# frozen_string_literal: true

module Ruby
  module Nes
    module Mappers
      # The cartridge board every mapper is built on (plan 19, decision 1). The CPU sees PRG ROM through four 8 KiB
      # windows, $8000, $A000, $C000 and $E000 (PrgMemory), and the PPU sees CHR through eight 1 KiB windows from $0000
      # (ChrMemory; plan 21, decision 8). The buses read from those two directly, whatever the board's class (plan 53).
      # The windows are MMC3's granularity (https://www.nesdev.org/wiki/MMC3), with which every other board's banks are
      # a whole number of windows (BankWindows). A board with registers only turns their writes into bank selections
      # (`write_register`). Out of the box $8000-$BFFF shows the first 16 KiB of PRG ROM and $C000-$FFFF the last 16
      # KiB, which is NROM-128 (both the same 16 KiB), NROM-256 and the fixed bank of UxROM
      # (https://www.nesdev.org/wiki/UxROM); CHR shows its first 8 KiB.
      #
      # PRG RAM at $6000-$7FFF is 8 KiB when the board says it has some (`prg_ram: true`), and a board may turn it off
      # (MMC1); without it, or off, the board does not drive the bus there. With the header's battery flag (iNES flags 6
      # bit 1, "battery-backed PRG RAM ($6000-7FFF)"), that RAM is the game's save: `battery_ram` hands a copy of its
      # bytes out and `battery_ram=` copies a save's bytes in, whether the board turned it off or not (plan 34,
      # decision 8); a battery flag on a board without PRG RAM saves nothing. Nothing answers $4020-$5FFF. No CHR ROM
      # means 8 KiB of CHR RAM (iNES page: CHR ROM size 0 "means the board uses CHR RAM"). Mirroring is the header's
      # until a board changes it; flags 6 bit 3 asks for four-screen VRAM, whatever the mirroring bit says (plan 21,
      # decision 7), until a board that controls its mirroring (AxROM, MMC1, MMC2, MMC4, Camerica) sets its own; MMC3
      # keeps it.
      # Every board is handed the CPU (`cpu=`: MMC1's clock, MMC3's IRQ line), the PPU (`ppu=`: MMC3's A12 clock) and
      # the register sync that catches the PPU up before a register write (`register_sync=`; plan 20 decision 1, plan 21
      # decisions 2 and 6). The PPU bus's nametables give themselves to the board (`nametables=`), which tells them
      # every mirroring it selects (`mirroring_changed`), instead of being asked on every nametable access (plan 30,
      # decision 3); a board selects one through the private `mirroring=`, at power-up or on a register write, which
      # catches the PPU up first. One nametables per board: a later `nametables=` replaces them.
      class Base
        PRG_ROM_START = PrgMemory::ROM_START
        # $C000-$FFFF, the upper half of PRG ROM's 32 KiB; banks of 16 and 32 KiB.
        PRG_UPPER_HALF_START = 0xC000
        PRG_HALF_AREA_SIZE = 16_384
        PRG_AREA_SIZE = 32_768
        CHR_START = ChrMemory::START
        # $1000-$1FFF, the upper half of the pattern tables; banks of 4 and 8 KiB.
        CHR_UPPER_HALF_START = 0x1000
        CHR_HALF_AREA_SIZE = 4_096
        CHR_AREA_SIZE = 8_192
        # The cycle of an IRQ that cannot come: later than any CPU cycle. An Integer, as Apu::NEVER, so the PPU's
        # `[event_cycle, irq_cycle].min` compares Integers only (plan 51).
        NEVER = 2**60

        attr_reader :mirroring
        # The PrgMemory the CPU bus reads from and the ChrMemory the PPU bus reads from: the same objects for as long as
        # the board lives.
        attr_reader :prg_memory, :chr_memory
        # The CPU, the board's clock (MMC1, plan 20 decision 1); the PPU, A12's clock (MMC3, plan 21 decision 2); the
        # Console::PpuRegisterSync that catches the PPU up before a register write (plan 21, decision 6).
        attr_writer :cpu, :ppu, :register_sync
        # The PPU bus's nametables, told `mirroring_changed(mirroring)` whenever the board selects one.
        attr_writer :nametables

        def initialize(cartridge, prg_ram: false)
          @prg_memory = PrgMemory.new(cartridge.prg_rom, ram: prg_ram, battery: cartridge.header.battery?)
          @chr_memory = ChrMemory.new(cartridge.chr_rom)
          @mirroring = cartridge.header.alternative_nametables? ? :four_screen : cartridge.header.mirroring
          leave_unconnected
          show_power_up_banks
        end

        # What PrgMemory#cpu_read answers. The CPU bus reads from `prg_memory` itself, never through this method.
        def cpu_read(address, data_bus) = @prg_memory.cpu_read(address, data_bus)

        # $8000-$FFFF goes to the board's registers, once the PPU caught up with the write (without a register sync,
        # in specs, at once); $6000-$7FFF to PRG RAM when it is on; the rest is ignored.
        def cpu_write(address, value)
          if address >= PRG_ROM_START
            @register_sync&.catch_up
            write_register(address, value)
          else
            @prg_memory.write_ram(address, value)
          end
        end

        # What ChrMemory#ppu_read answers, its watcher told. The PPU bus reads from `chr_memory` itself, never through
        # this method.
        def ppu_read(address) = @chr_memory.ppu_read(address)

        # The PPU put `address` on its bus without reading or writing: v after a PPUADDR write or a PPUDATA increment,
        # outside rendering (plan 21, decision 10). Only a board that watches the bus (MMC3's A12) does anything with
        # it.
        def ppu_address(_address); end

        # The earliest CPU cycle on which the PPU's fetches could make the board assert its IRQ, the PPU standing on
        # `cycle`: the console catches the PPU up by then (plan 28, decision 3). A board without such an IRQ answers
        # NEVER.
        def earliest_irq_cycle(_cycle) = NEVER

        # PrgMemory#battery_ram: a copy of the save, nil when the board has none.
        def battery_ram = @prg_memory.battery_ram

        # PrgMemory#battery_ram=: copies the 8 KiB of a save in.
        def battery_ram=(bytes)
          @prg_memory.battery_ram = bytes
        end

        # Hands a board loaded from a save state its cartridge's PRG ROM, and its CHR ROM when it has one. The cartridge
        # is the one the board was built from (Saves::ConsoleState checks the ROM's digest before loading).
        def reattach_rom(cartridge)
          @prg_memory.reattach_rom(cartridge.prg_rom)
          @chr_memory.reattach_rom(cartridge.chr_rom)
        end

        # CHR ROM ignores writes; CHR RAM keeps them.
        def ppu_write(address, value)
          @chr_memory.ppu_write(address, value)
        end

        private

        # The CPU, the PPU, the register sync and the nametables are handed over once the console and the PPU bus exist.
        def leave_unconnected
          @cpu = nil
          @ppu = nil
          @register_sync = nil
          @nametables = nil
        end

        # Selects a nametable arrangement and tells the nametables.
        def mirroring=(mirroring)
          @mirroring = mirroring
          @nametables&.mirroring_changed(mirroring)
        end

        # A board without registers ignores writes to $8000-$FFFF.
        def write_register(_address, _value); end

        # The value a board with AND-type bus conflicts latches when the CPU writes `value` to `address` in PRG ROM:
        # the ROM drives its byte there at the same time, and "an emulator should use the bitwise AND of the value from
        # the CPU and the value from the ROM" (https://www.nesdev.org/wiki/Bus_conflict). CNROM, GxROM and BNROM (plan
        # 46, decision 2). Called on register writes, off the hot path.
        def bus_conflict(address, value)
          value & cpu_read(address, value) # glossary: bitwise-and
        end

        # Shows the PRG ROM bank `bank`, counted in banks of `size` bytes (a whole number of 8 KiB windows), from
        # `address` on: `select_prg_bank(PRG_UPPER_HALF_START, 3, PRG_HALF_AREA_SIZE)` shows the fourth 16 KiB at
        # $C000-$FFFF. A bank past the end wraps around PRG ROM (BankWindows). Called on register writes, off the hot
        # path.
        def select_prg_bank(address, bank, size)
          @prg_memory.select_bank(address, bank, size)
        end

        # The number of the last bank of `size` bytes of PRG ROM.
        def last_prg_bank(size) = @prg_memory.last_bank(size)

        # Shows the CHR bank `bank`, counted in banks of `size` bytes (a whole number of 1 KiB windows), from `address`
        # on, wrapped around the CHR size as select_prg_bank wraps PRG.
        def select_chr_bank(address, bank, size)
          @chr_memory.select_bank(address, bank, size)
        end

        # Turns PRG RAM on or off (MMC1's PRG bank bit 4); only for a board built with `prg_ram: true`.
        def enable_prg_ram(enabled)
          @prg_memory.enable_ram(enabled)
        end

        # The first and the last 16 KiB of PRG ROM, the first 8 KiB of CHR.
        def show_power_up_banks
          select_prg_bank(PRG_ROM_START, 0, PRG_HALF_AREA_SIZE)
          select_prg_bank(PRG_UPPER_HALF_START, last_prg_bank(PRG_HALF_AREA_SIZE), PRG_HALF_AREA_SIZE)
          select_chr_bank(CHR_START, 0, CHR_AREA_SIZE)
        end
      end
    end
  end
end
