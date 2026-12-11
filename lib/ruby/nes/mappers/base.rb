# frozen_string_literal: true

module Ruby
  module Nes
    module Mappers
      # The cartridge board every mapper is built on (plan 19, decision 1). The CPU sees PRG ROM through four 8 KiB
      # windows, $8000, $A000, $C000 and $E000, and the PPU sees CHR through eight 1 KiB windows from $0000 (plan 21,
      # decision 8): MMC3's granularity (https://www.nesdev.org/wiki/MMC3), with which every other board's banks are a
      # whole number of windows (BankWindows). A board with registers only turns their writes into bank selections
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
        PRG_RAM_START = 0x6000
        PRG_ROM_START = 0x8000
        # $6000-$7FFF folds onto the 8 KiB of PRG RAM.
        PRG_RAM_MIRROR_MASK = 0x1FFF
        PRG_RAM_SIZE = 8_192
        PRG_WINDOW_SIZE = 8_192
        PRG_WINDOW_COUNT = 4
        # Address bits 14-13 tell the window: $8000-$9FFF is 0 … $E000-$FFFF is 3.
        PRG_WINDOW_SELECT_MASK = 0x6000
        PRG_WINDOW_SELECT_SHIFT = 13
        # The address bits within an 8 KiB window.
        PRG_WINDOW_OFFSET_MASK = 0x1FFF
        # $C000-$FFFF, the upper half of PRG ROM's 32 KiB; banks of 16 and 32 KiB.
        PRG_UPPER_HALF_START = 0xC000
        PRG_HALF_AREA_SIZE = 16_384
        PRG_AREA_SIZE = 32_768
        CHR_START = 0x0000
        CHR_RAM_SIZE = 8_192
        CHR_WINDOW_SIZE = 1_024
        CHR_WINDOW_COUNT = 8
        # Address bits 12-10 tell the window: $0000-$03FF is 0 … $1C00-$1FFF is 7.
        CHR_WINDOW_SELECT_MASK = 0x1C00
        CHR_WINDOW_SELECT_SHIFT = 10
        # The address bits within a 1 KiB window.
        CHR_WINDOW_OFFSET_MASK = 0x03FF
        # $1000-$1FFF, the upper half of the pattern tables; banks of 4 and 8 KiB.
        CHR_UPPER_HALF_START = 0x1000
        CHR_HALF_AREA_SIZE = 4_096
        CHR_AREA_SIZE = 8_192
        # The cycle of an IRQ that cannot come: later than any CPU cycle. An Integer, as Apu::NEVER, so the PPU's
        # `[event_cycle, irq_cycle].min` compares Integers only (plan 51).
        NEVER = 2**60

        attr_reader :mirroring
        # The CPU, the board's clock (MMC1, plan 20 decision 1); the PPU, A12's clock (MMC3, plan 21 decision 2); the
        # Console::PpuRegisterSync that catches the PPU up before a register write (plan 21, decision 6).
        attr_writer :cpu, :ppu, :register_sync
        # The PPU bus's nametables, told `mirroring_changed(mirroring)` whenever the board selects one.
        attr_writer :nametables

        def initialize(cartridge, prg_ram: false)
          @prg_rom = cartridge.prg_rom
          @prg_windows = BankWindows.new(
            memory_size: @prg_rom.size,
            window_size: PRG_WINDOW_SIZE,
            window_count: PRG_WINDOW_COUNT,
            first_address: PRG_ROM_START
          )
          @prg_window_offsets = @prg_windows.offsets
          install_prg_ram(prg_ram, battery: cartridge.header.battery?)
          @chr_writable = cartridge.chr_rom.empty?
          @chr = @chr_writable ? Array.new(CHR_RAM_SIZE, 0) : cartridge.chr_rom
          @chr_windows = BankWindows.new(
            memory_size: @chr.size,
            window_size: CHR_WINDOW_SIZE,
            window_count: CHR_WINDOW_COUNT,
            first_address: CHR_START
          )
          @chr_window_offsets = @chr_windows.offsets
          @mirroring = cartridge.header.alternative_nametables? ? :four_screen : cartridge.header.mirroring
          leave_unconnected
          show_power_up_banks
        end

        # Returns what is left on the CPU data bus: a PRG ROM byte through its window, a PRG RAM byte, or `data_bus`
        # untouched where the board does not drive the bus. The CPU bus only hands addresses from $4020.
        def cpu_read(address, data_bus)
          if address >= PRG_ROM_START
            window = (address & PRG_WINDOW_SELECT_MASK) >> PRG_WINDOW_SELECT_SHIFT # glossary: bit-field
            @prg_rom[@prg_window_offsets[window] + (address & PRG_WINDOW_OFFSET_MASK)] # glossary: low-bits
          elsif address >= PRG_RAM_START && @prg_ram_enabled
            @prg_ram[address & PRG_RAM_MIRROR_MASK] # glossary: mirror-down
          else
            data_bus
          end
        end

        # $8000-$FFFF goes to the board's registers, once the PPU caught up with the write (without a register sync,
        # in specs, at once); $6000-$7FFF to PRG RAM when it is on; the rest is ignored.
        def cpu_write(address, value)
          if address >= PRG_ROM_START
            @register_sync&.catch_up
            write_register(address, value)
          elsif address >= PRG_RAM_START && @prg_ram_enabled
            @prg_ram[address & PRG_RAM_MIRROR_MASK] = value # glossary: mirror-down
          end
        end

        # The PPU bus only hands pattern table addresses, $0000-$1FFF.
        def ppu_read(address)
          window = (address & CHR_WINDOW_SELECT_MASK) >> CHR_WINDOW_SELECT_SHIFT # glossary: bit-field
          @chr[@chr_window_offsets[window] + (address & CHR_WINDOW_OFFSET_MASK)] # glossary: low-bits
        end

        # The PPU put `address` on its bus without reading or writing: v after a PPUADDR write or a PPUDATA increment,
        # outside rendering (plan 21, decision 10). Only a board that watches the bus (MMC3's A12) does anything with
        # it.
        def ppu_address(_address); end

        # The earliest CPU cycle on which the PPU's fetches could make the board assert its IRQ, the PPU standing on
        # `cycle`: the console catches the PPU up by then (plan 28, decision 3). A board without such an IRQ answers
        # NEVER.
        def earliest_irq_cycle(_cycle) = NEVER

        # A copy of the battery-backed PRG RAM, $6000 first; nil when the board has none. Off the hot path.
        def battery_ram = (@prg_ram.dup if @battery)

        # Copies the 8 KiB of a save into the battery-backed PRG RAM, keeping the array the CPU reads; only for a board
        # whose `battery_ram` is not nil. Raises ArgumentError for another size, leaving the RAM as it was. Off the hot
        # path.
        def battery_ram=(bytes)
          unless bytes.size == PRG_RAM_SIZE
            raise ArgumentError, "#{bytes.size} bytes, but a battery save has #{PRG_RAM_SIZE}"
          end

          @prg_ram.replace(bytes)
        end

        # The board as a save state carries it (plan 35, decision 1): every instance variable, a subclass's too, with
        # nil in place of the PRG ROM and of CHR when it is ROM, which the game already has. The nil keeps each variable
        # where a new board has it, so a restored board has a new one's shape. Off the hot path.
        def marshal_dump
          instance_variables.to_h { [it, rom_variable?(it) ? nil : instance_variable_get(it)] }
        end

        # A board built by Marshal.load has no ROM until `reattach_rom` hands it back.
        def marshal_load(variables)
          variables.each { |name, value| instance_variable_set(name, value) }
        end

        # Hands a board loaded from a save state its cartridge's PRG ROM, and its CHR ROM when it has one: CHR RAM came
        # with the state. The cartridge is the one the board was built from (Saves::ConsoleState checks the ROM's
        # digest before loading).
        def reattach_rom(cartridge)
          @prg_rom = cartridge.prg_rom
          @chr = cartridge.chr_rom unless @chr_writable
        end

        # CHR ROM ignores writes; CHR RAM keeps them.
        def ppu_write(address, value)
          return unless @chr_writable

          window = (address & CHR_WINDOW_SELECT_MASK) >> CHR_WINDOW_SELECT_SHIFT # glossary: bit-field
          @chr[@chr_window_offsets[window] + (address & CHR_WINDOW_OFFSET_MASK)] = value # glossary: low-bits
        end

        private

        def rom_variable?(name) = name == :@prg_rom || (name == :@chr && !@chr_writable)

        # 8 KiB of PRG RAM, on, when the board has some; it keeps the game's save when the header says it has a battery.
        def install_prg_ram(prg_ram, battery:)
          @prg_ram_enabled = prg_ram
          @prg_ram = prg_ram ? Array.new(PRG_RAM_SIZE, 0) : []
          @battery = prg_ram && battery
        end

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
          @prg_windows.select(address, bank, size)
        end

        # The number of the last bank of `size` bytes of PRG ROM.
        def last_prg_bank(size) = @prg_windows.last_bank(size)

        # Shows the CHR bank `bank`, counted in banks of `size` bytes (a whole number of 1 KiB windows), from `address`
        # on, wrapped around the CHR size as select_prg_bank wraps PRG.
        def select_chr_bank(address, bank, size)
          @chr_windows.select(address, bank, size)
        end

        # Turns PRG RAM on or off (MMC1's PRG bank bit 4); only for a board built with `prg_ram: true`.
        def enable_prg_ram(enabled)
          @prg_ram_enabled = enabled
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
