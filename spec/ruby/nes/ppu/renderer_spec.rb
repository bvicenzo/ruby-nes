# frozen_string_literal: true

# The renderer runs, on each dot, the steps the schedule gives (plan 13), as a per-dot pipeline (plan 25, decision 7).
# It owns the background's shift registers (https://www.nesdev.org/wiki/PPU_rendering): 16 bits each, two of pattern and
# two of attribute; a reload puts the fetched tile's pattern bytes and its palette's two bits, each repeated 8 times, in
# the low byte behind the tile on screen, and every shift moves them left one bit; the pixel is the 4 bits at bit 15 -
# fine X, palette high and low then pattern high and low. It draws at x = dot - 1 of the scanline (plan 13, decision 5):
# a background pixel whose pattern value (bits 1-0) is 0 is transparent, and each layer shows from its first visible
# column on (PPUMASK bits 1-4, LayerVisibility). Where only one layer is opaque its entry is drawn, a sprite's without
# SpriteLine's priority and sprite 0 marks; where both are, the priority multiplexer decides and checks the sprite 0 hit
# (https://www.nesdev.org/wiki/PPU_sprite_priority), and only then is it asked. It also runs the forced blank, the
# fetches and the v updates, hands the sprite steps to the sprite renderer, and passes the PPUCTRL and PPUMASK settings
# the Ppu tells it to the part that uses each. It runs a range of a scanline's dots per call, the dot clock standing on
# the first one: whole tiles of a visible line as one sequence when the range covers them, the other dots one at a time
# (plan 28, decisions 5 and 6).
RSpec.describe Ruby::Nes::Ppu::Renderer do
  describe '#run_dots' do
    let(:scroll_registers) do
      instance_double(
        Ruby::Nes::Ppu::ScrollRegisters,
        fine_x: 0,
        increment_coarse_x: nil,
        increment_y: nil,
        copy_horizontal_position: nil,
        copy_vertical_position: nil
      )
    end
    let(:fetcher) do
      instance_double(
        Ruby::Nes::Ppu::BackgroundFetcher,
        fetch_nametable_byte: nil,
        fetch_attribute: nil,
        fetch_pattern_low: nil,
        fetch_pattern_high: nil
      )
    end
    let(:picture) { PaletteEntryPicture.build }
    let(:sprite_line) { Ruby::Nes::Ppu::SpriteLine.new }
    let(:sprite_renderer) do
      instance_double(
        Ruby::Nes::Ppu::SpriteRenderer,
        line_entries: sprite_line.entries,
        occupied_tiles: sprite_line.occupied_tiles
      )
    end
    let(:multiplexer) { instance_double(Ruby::Nes::Ppu::PriorityMultiplexer, palette_entry: 0x15) }

    context 'when the range has no step' do
      subject(:renderer) do
        described_class.new(scroll_registers:, fetcher:, picture:, sprite_renderer:, multiplexer:, schedule:)
      end

      let(:schedule) { instance_double(Ruby::Nes::Ppu::RenderSchedule, line: ScheduleLines.build({})) }

      before { renderer.run_dots(250, 0, 340) }

      it 'touches nothing', :aggregate_failures do
        expect(picture.drawn_frame).to all(be_zero)
        expect(fetcher).not_to have_received(:fetch_nametable_byte)
        expect(fetcher).not_to have_received(:fetch_attribute)
        expect(fetcher).not_to have_received(:fetch_pattern_low)
        expect(fetcher).not_to have_received(:fetch_pattern_high)
        expect(scroll_registers).not_to have_received(:increment_coarse_x)
        expect(scroll_registers).not_to have_received(:increment_y)
        expect(scroll_registers).not_to have_received(:copy_horizontal_position)
        expect(scroll_registers).not_to have_received(:copy_vertical_position)
      end
    end

    # Each tile below is reloaded, then shifted 8 times onto the screen, before the dot drawn.
    context 'when the dot reloads the shifters' do
      subject(:renderer) do
        described_class.new(
          scroll_registers:,
          fetcher:,
          picture:,
          sprite_renderer:,
          multiplexer:,
          schedule:,
          background_visibility:,
          sprite_visibility:
        )
      end

      let(:schedule) { instance_double(Ruby::Nes::Ppu::RenderSchedule) }
      let(:background_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }
      let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }

      before do
        allow(schedule).to receive(:line).and_return(
          ScheduleLines.build(
            1 => Ruby::Nes::Ppu::RenderSchedule::RELOAD,
            2..9 => Ruby::Nes::Ppu::RenderSchedule::SHIFT,
            10 => Ruby::Nes::Ppu::RenderSchedule::RELOAD,
            11 => Ruby::Nes::Ppu::RenderSchedule::PIXEL,
            12..19 => Ruby::Nes::Ppu::RenderSchedule::SHIFT,
            20 => Ruby::Nes::Ppu::RenderSchedule::PIXEL
          )
        )
        allow(fetcher).to receive(:pattern_low).and_return(0x80, 0x00)
        allow(fetcher).to receive(:pattern_high).and_return(0x00, 0x80)
        allow(fetcher).to receive(:palette).and_return(0b01, 0b10)
        renderer.run_dots(100, 1, 20)
      end

      it(
        "puts the fetched tile behind the one on screen, the palette's two bits spread over its 8 pixels",
        :aggregate_failures
      ) do
        expect(PaletteEntryPicture.entries(picture, row: 100, columns: [10])).to eq([0b01_01])
        expect(PaletteEntryPicture.entries(picture, row: 100, columns: [19])).to eq([0b10_10])
      end
    end

    context 'when the dot shifts' do
      subject(:renderer) do
        described_class.new(
          scroll_registers:,
          fetcher:,
          picture:,
          sprite_renderer:,
          multiplexer:,
          schedule:,
          background_visibility:,
          sprite_visibility:
        )
      end

      let(:schedule) { instance_double(Ruby::Nes::Ppu::RenderSchedule) }
      let(:background_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }
      let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }

      before do
        allow(schedule).to receive(:line).and_return(
          ScheduleLines.build(
            321 => Ruby::Nes::Ppu::RenderSchedule::RELOAD,
            322..330 => Ruby::Nes::Ppu::RenderSchedule::SHIFT,
            1 => Ruby::Nes::Ppu::RenderSchedule::PIXEL
          )
        )
        allow(fetcher).to receive_messages(pattern_low: 0b0100_0000, pattern_high: 0x00, palette: 0b00)
        renderer.run_dots(99, 321, 330)
        renderer.run_dots(100, 1, 1)
      end

      it 'brings the next pixel under fine X' do
        expect(PaletteEntryPicture.entries(picture, row: 100, columns: [0])).to eq([0b00_01])
      end
    end

    context 'when the dot draws a pixel and shifts' do
      subject(:renderer) do
        described_class.new(
          scroll_registers:,
          fetcher:,
          picture:,
          sprite_renderer:,
          multiplexer:,
          schedule:,
          background_visibility:,
          sprite_visibility:
        )
      end

      let(:schedule) { instance_double(Ruby::Nes::Ppu::RenderSchedule) }
      let(:background_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }
      let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }

      before do
        allow(schedule).to receive(:line).and_return(
          ScheduleLines.build(
            321 => Ruby::Nes::Ppu::RenderSchedule::RELOAD,
            322..329 => Ruby::Nes::Ppu::RenderSchedule::SHIFT,
            1 => Ruby::Nes::Ppu::RenderSchedule::PIXEL | Ruby::Nes::Ppu::RenderSchedule::SHIFT
          )
        )
        allow(fetcher).to receive_messages(pattern_low: 0b1000_0000, pattern_high: 0x00, palette: 0b00)
        renderer.run_dots(99, 321, 329)
        renderer.run_dots(100, 1, 1)
      end

      it 'draws before shifting' do
        expect(PaletteEntryPicture.entries(picture, row: 100, columns: [0])).to eq([0b00_01])
      end
    end

    context 'when the dot draws a pixel' do
      subject(:renderer) do
        described_class.new(
          scroll_registers:,
          fetcher:,
          picture:,
          sprite_renderer:,
          multiplexer:,
          schedule:,
          background_visibility:,
          sprite_visibility:
        )
      end

      let(:schedule) { instance_double(Ruby::Nes::Ppu::RenderSchedule) }

      before do
        allow(schedule).to receive(:line).and_return(
          ScheduleLines.build(
            321 => Ruby::Nes::Ppu::RenderSchedule::RELOAD,
            322..329 => Ruby::Nes::Ppu::RenderSchedule::SHIFT,
            1 => Ruby::Nes::Ppu::RenderSchedule::PIXEL
          )
        )
      end

      # The tile on screen: pattern low 1000 0000 and high 0000 0001, palette 01, so its leftmost pixel is palette 01
      # with pattern 01, and its rightmost palette 01 with pattern 10.
      context 'and fine X is 0' do
        let(:background_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }
        let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }

        before do
          allow(fetcher).to receive_messages(pattern_low: 0b1000_0000, pattern_high: 0b0000_0001, palette: 0b01)
          renderer.run_dots(99, 321, 329)
          renderer.run_dots(100, 1, 1)
        end

        it 'draws the leftmost pixel of the tile on screen, palette and pattern bits together' do
          expect(PaletteEntryPicture.entries(picture, row: 100, columns: [0])).to eq([0b01_01])
        end
      end

      context 'and fine X is 7' do
        let(:background_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }
        let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }

        before do
          allow(scroll_registers).to receive(:fine_x).and_return(7)
          allow(fetcher).to receive_messages(pattern_low: 0b1000_0000, pattern_high: 0b0000_0001, palette: 0b01)
          renderer.run_dots(99, 321, 329)
          renderer.run_dots(100, 1, 1)
        end

        it 'draws the rightmost pixel of the tile on screen' do
          expect(PaletteEntryPicture.entries(picture, row: 100, columns: [0])).to eq([0b01_10])
        end
      end

      # The background tile's pixel is palette 10 with pattern 01 (entry $09) when opaque; the sprite placed at column 0
      # is palette 7 with pattern 01 (entry $1D), behind the background and sprite 0 ($7D in the line).
      context 'and the background pixel is transparent' do
        let(:background_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }

        context 'and the sprite entry is empty' do
          let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }

          before do
            allow(fetcher).to receive_messages(pattern_low: 0x00, pattern_high: 0x00, palette: 0b10)
            renderer.run_dots(99, 321, 329)
            renderer.run_dots(100, 1, 1)
          end

          it 'draws the backdrop entry' do
            expect(PaletteEntryPicture.entries(picture, row: 100, columns: [0])).to eq([0x00])
          end
        end

        context 'and the sprite pixel is left of its first visible column' do
          let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: false) }

          before do
            allow(fetcher).to receive_messages(pattern_low: 0x00, pattern_high: 0x00, palette: 0b10)
            sprite_line.place(0, 0b1000_0000, 0b0000_0000, 0x23, true)
            renderer.run_dots(99, 321, 329)
            renderer.run_dots(100, 1, 1)
          end

          it 'draws the backdrop entry' do
            expect(PaletteEntryPicture.entries(picture, row: 100, columns: [0])).to eq([0x00])
          end
        end

        context 'and the sprite pixel is at its first visible column' do
          let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }

          before do
            allow(fetcher).to receive_messages(pattern_low: 0x00, pattern_high: 0x00, palette: 0b10)
            sprite_line.place(0, 0b1000_0000, 0b0000_0000, 0x23, true)
            renderer.run_dots(99, 321, 329)
            renderer.run_dots(100, 1, 1)
          end

          it "draws the sprite's entry without its marks, not asking the multiplexer", :aggregate_failures do
            expect(PaletteEntryPicture.entries(picture, row: 100, columns: [0])).to eq([0x1D])
            expect(multiplexer).not_to have_received(:palette_entry)
          end
        end
      end

      context 'and the background pixel is opaque' do
        context 'but it is left of its first visible column' do
          let(:background_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: false) }

          context 'and the sprite entry is empty' do
            let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }

            before do
              allow(fetcher).to receive_messages(pattern_low: 0xFF, pattern_high: 0x00, palette: 0b10)
              renderer.run_dots(99, 321, 329)
              renderer.run_dots(100, 1, 1)
            end

            it 'draws the backdrop entry' do
              expect(PaletteEntryPicture.entries(picture, row: 100, columns: [0])).to eq([0x00])
            end
          end

          context 'and the sprite pixel is left of its first visible column' do
            let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: false) }

            before do
              allow(fetcher).to receive_messages(pattern_low: 0xFF, pattern_high: 0x00, palette: 0b10)
              sprite_line.place(0, 0b1000_0000, 0b0000_0000, 0x23, true)
              renderer.run_dots(99, 321, 329)
              renderer.run_dots(100, 1, 1)
            end

            it 'draws the backdrop entry' do
              expect(PaletteEntryPicture.entries(picture, row: 100, columns: [0])).to eq([0x00])
            end
          end

          context 'and the sprite pixel is at its first visible column' do
            let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }

            before do
              allow(fetcher).to receive_messages(pattern_low: 0xFF, pattern_high: 0x00, palette: 0b10)
              sprite_line.place(0, 0b1000_0000, 0b0000_0000, 0x23, true)
              renderer.run_dots(99, 321, 329)
              renderer.run_dots(100, 1, 1)
            end

            it "draws the sprite's palette entry, without asking the multiplexer", :aggregate_failures do
              expect(PaletteEntryPicture.entries(picture, row: 100, columns: [0])).to eq([0x1D])
              expect(multiplexer).not_to have_received(:palette_entry)
            end
          end
        end

        context 'and it is at its first visible column' do
          let(:background_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }

          context 'and the sprite entry is empty' do
            let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }

            before do
              allow(fetcher).to receive_messages(pattern_low: 0xFF, pattern_high: 0x00, palette: 0b10)
              renderer.run_dots(99, 321, 329)
              renderer.run_dots(100, 1, 1)
            end

            it 'draws the background entry' do
              expect(PaletteEntryPicture.entries(picture, row: 100, columns: [0])).to eq([0x09])
            end
          end

          context 'and the sprite pixel is left of its first visible column' do
            let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: false) }

            before do
              allow(fetcher).to receive_messages(pattern_low: 0xFF, pattern_high: 0x00, palette: 0b10)
              sprite_line.place(0, 0b1000_0000, 0b0000_0000, 0x23, true)
              renderer.run_dots(99, 321, 329)
              renderer.run_dots(100, 1, 1)
            end

            it 'draws the background entry, without asking the multiplexer', :aggregate_failures do
              expect(PaletteEntryPicture.entries(picture, row: 100, columns: [0])).to eq([0x09])
              expect(multiplexer).not_to have_received(:palette_entry)
            end
          end

          context 'and the sprite pixel is at its first visible column' do
            let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }

            before do
              allow(fetcher).to receive_messages(pattern_low: 0xFF, pattern_high: 0x00, palette: 0b10)
              sprite_line.place(0, 0b1000_0000, 0b0000_0000, 0x23, true)
              renderer.run_dots(99, 321, 329)
              renderer.run_dots(100, 1, 1)
            end

            it "draws the multiplexer's entry for both", :aggregate_failures do
              expect(PaletteEntryPicture.entries(picture, row: 100, columns: [0])).to eq([0x15])
              expect(multiplexer).to have_received(:palette_entry).with(0, 0x09, 0x7D)
            end
          end
        end
      end
    end

    context 'when the dot draws a forced blank pixel' do
      subject(:renderer) do
        described_class.new(scroll_registers:, fetcher:, picture:, sprite_renderer:, multiplexer:, schedule:)
      end

      let(:schedule) do
        instance_double(
          Ruby::Nes::Ppu::RenderSchedule,
          line: ScheduleLines.build(10 => Ruby::Nes::Ppu::RenderSchedule::FORCED_BLANK_PIXEL)
        )
      end

      before do
        allow(scroll_registers).to receive(:vram_address).and_return(0x3F05)
        renderer.run_dots(239, 10, 10)
      end

      it 'draws the forced blank at x dot - 1 of the scanline with v' do
        expect(PaletteEntryPicture.entries(picture, row: 239, columns: [9])).to eq([0x05])
      end
    end

    context 'when the dot fetches the nametable byte' do
      subject(:renderer) do
        described_class.new(scroll_registers:, fetcher:, picture:, sprite_renderer:, multiplexer:, schedule:)
      end

      let(:schedule) do
        instance_double(
          Ruby::Nes::Ppu::RenderSchedule,
          line: ScheduleLines.build(1 => Ruby::Nes::Ppu::RenderSchedule::FETCH_NAMETABLE)
        )
      end

      before { renderer.run_dots(0, 1, 1) }

      it 'fetches it' do
        expect(fetcher).to have_received(:fetch_nametable_byte)
      end
    end

    context 'when the dot fetches the attribute byte' do
      subject(:renderer) do
        described_class.new(scroll_registers:, fetcher:, picture:, sprite_renderer:, multiplexer:, schedule:)
      end

      let(:schedule) do
        instance_double(
          Ruby::Nes::Ppu::RenderSchedule,
          line: ScheduleLines.build(3 => Ruby::Nes::Ppu::RenderSchedule::FETCH_ATTRIBUTE)
        )
      end

      before { renderer.run_dots(0, 3, 3) }

      it 'fetches it' do
        expect(fetcher).to have_received(:fetch_attribute)
      end
    end

    context 'when the dot fetches the low pattern byte' do
      subject(:renderer) do
        described_class.new(scroll_registers:, fetcher:, picture:, sprite_renderer:, multiplexer:, schedule:)
      end

      let(:schedule) do
        instance_double(
          Ruby::Nes::Ppu::RenderSchedule,
          line: ScheduleLines.build(5 => Ruby::Nes::Ppu::RenderSchedule::FETCH_PATTERN_LOW)
        )
      end

      before { renderer.run_dots(0, 5, 5) }

      it 'fetches it' do
        expect(fetcher).to have_received(:fetch_pattern_low)
      end
    end

    # The clock stands on the range's first dot when it is called: the board's A12 watch reads it on each pattern fetch
    # (plan 28, decision 5).
    context 'when a dot of the range fetches a pattern byte' do
      subject(:renderer) do
        described_class.new(scroll_registers:, fetcher:, picture:, sprite_renderer:, multiplexer:, schedule:, clock:)
      end

      let(:schedule) do
        instance_double(
          Ruby::Nes::Ppu::RenderSchedule,
          line: ScheduleLines.build(5 => Ruby::Nes::Ppu::RenderSchedule::FETCH_PATTERN_LOW)
        )
      end
      let(:clock) { instance_double(Ruby::Nes::Ppu::DotClock, elapsed_dots: 1_000, :elapsed_dots= => nil) }

      before { renderer.run_dots(0, 1, 5) }

      it "moves the clock to the fetch's dot first", :aggregate_failures do
        expect(clock).to have_received(:elapsed_dots=).with(1_004).ordered
        expect(fetcher).to have_received(:fetch_pattern_low).ordered
      end
    end

    context 'when the dot fetches the high pattern byte' do
      subject(:renderer) do
        described_class.new(scroll_registers:, fetcher:, picture:, sprite_renderer:, multiplexer:, schedule:)
      end

      let(:schedule) do
        instance_double(
          Ruby::Nes::Ppu::RenderSchedule,
          line: ScheduleLines.build(7 => Ruby::Nes::Ppu::RenderSchedule::FETCH_PATTERN_HIGH)
        )
      end

      before { renderer.run_dots(0, 7, 7) }

      it 'fetches it' do
        expect(fetcher).to have_received(:fetch_pattern_high)
      end
    end

    context 'when the dot increments coarse X' do
      subject(:renderer) do
        described_class.new(scroll_registers:, fetcher:, picture:, sprite_renderer:, multiplexer:, schedule:)
      end

      let(:schedule) do
        instance_double(
          Ruby::Nes::Ppu::RenderSchedule,
          line: ScheduleLines.build(8 => Ruby::Nes::Ppu::RenderSchedule::INCREMENT_COARSE_X)
        )
      end

      before { renderer.run_dots(0, 8, 8) }

      it 'increments it in v' do
        expect(scroll_registers).to have_received(:increment_coarse_x)
      end
    end

    context 'when the dot increments Y' do
      subject(:renderer) do
        described_class.new(scroll_registers:, fetcher:, picture:, sprite_renderer:, multiplexer:, schedule:)
      end

      let(:schedule) do
        instance_double(
          Ruby::Nes::Ppu::RenderSchedule,
          line: ScheduleLines.build(256 => Ruby::Nes::Ppu::RenderSchedule::INCREMENT_Y)
        )
      end

      before { renderer.run_dots(0, 256, 256) }

      it 'increments it in v' do
        expect(scroll_registers).to have_received(:increment_y)
      end
    end

    context 'when the dot copies the horizontal position' do
      subject(:renderer) do
        described_class.new(scroll_registers:, fetcher:, picture:, sprite_renderer:, multiplexer:, schedule:)
      end

      let(:schedule) do
        instance_double(
          Ruby::Nes::Ppu::RenderSchedule,
          line: ScheduleLines.build(257 => Ruby::Nes::Ppu::RenderSchedule::COPY_HORIZONTAL)
        )
      end

      before { renderer.run_dots(0, 257, 257) }

      it 'copies it from t to v' do
        expect(scroll_registers).to have_received(:copy_horizontal_position)
      end
    end

    context 'when the dot copies the vertical position' do
      subject(:renderer) do
        described_class.new(scroll_registers:, fetcher:, picture:, sprite_renderer:, multiplexer:, schedule:)
      end

      let(:schedule) do
        instance_double(
          Ruby::Nes::Ppu::RenderSchedule,
          line: ScheduleLines.build(280 => Ruby::Nes::Ppu::RenderSchedule::COPY_VERTICAL)
        )
      end

      before { renderer.run_dots(261, 280, 280) }

      it 'copies it from t to v' do
        expect(scroll_registers).to have_received(:copy_vertical_position)
      end
    end

    context 'when the dot has sprite steps' do
      subject(:renderer) do
        described_class.new(scroll_registers:, fetcher:, picture:, sprite_renderer:, multiplexer:, schedule:)
      end

      let(:schedule) do
        instance_double(
          Ruby::Nes::Ppu::RenderSchedule,
          line: ScheduleLines.build(
            263 => Ruby::Nes::Ppu::RenderSchedule::FETCH_SPRITE_HIGH | Ruby::Nes::Ppu::RenderSchedule::LOAD_SPRITE
          )
        )
      end

      before do
        allow(sprite_renderer).to receive(:run_steps)
        renderer.run_dots(100, 263, 263)
      end

      it 'tells the sprite renderer the steps, the scanline and the dot' do
        expect(sprite_renderer).to have_received(:run_steps).with(
          Ruby::Nes::Ppu::RenderSchedule::FETCH_SPRITE_HIGH | Ruby::Nes::Ppu::RenderSchedule::LOAD_SPRITE,
          100,
          263
        )
      end
    end

    # A visible line's tile runs whole when the range reaches its last dot: the same steps as its 8 dots one at a time
    # (plan 28, decision 6).
    context 'when the range covers a whole tile' do
      subject(:renderer) do
        described_class.new(
          scroll_registers:,
          fetcher:,
          picture:,
          sprite_renderer:,
          multiplexer:,
          schedule:,
          background_visibility:,
          sprite_visibility:,
          clock:
        )
      end

      let(:schedule) { instance_double(Ruby::Nes::Ppu::RenderSchedule) }
      let(:clock) { instance_double(Ruby::Nes::Ppu::DotClock, :elapsed_dots= => nil) }

      # Dots 321-329 of the line before put a tile on screen, pattern low 1000 0001 with palette 01: its pixels 0 and
      # 7 are entry $05, the others transparent. The schedule and the clock answer that range first, then the tile's: the
      # clock stands on 5000, then on 1000, so the tile's fetches see 1000-1006.
      context 'and it is the first of the line' do
        let(:background_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }
        let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }

        before do
          allow(schedule).to receive(:line).and_return(
            ScheduleLines.build(321 => Ruby::Nes::Ppu::RenderSchedule::RELOAD, 322..329 => Ruby::Nes::Ppu::RenderSchedule::SHIFT),
            Ruby::Nes::Ppu::RenderSchedule::VISIBLE_LINE
          )
          allow(clock).to receive(:elapsed_dots).and_return(5_000, 1_000)
          allow(fetcher).to receive_messages(pattern_low: 0b1000_0001, pattern_high: 0x00, palette: 0b01)
          renderer.run_dots(99, 321, 329)
          renderer.run_dots(100, 1, 8)
        end

        it 'draws its 8 pixels' do
          expect(PaletteEntryPicture.entries(picture, row: 100, columns: 0..7))
            .to eq([0x05, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x05])
        end

        it 'fetches its four bytes, the clock on the dot of each', :aggregate_failures do
          expect(clock).to have_received(:elapsed_dots=).with(1_000).ordered
          expect(fetcher).to have_received(:fetch_nametable_byte).ordered
          expect(clock).to have_received(:elapsed_dots=).with(1_002).ordered
          expect(fetcher).to have_received(:fetch_attribute).ordered
          expect(clock).to have_received(:elapsed_dots=).with(1_004).ordered
          expect(fetcher).to have_received(:fetch_pattern_low).ordered
          expect(clock).to have_received(:elapsed_dots=).with(1_006).ordered
          expect(fetcher).to have_received(:fetch_pattern_high).ordered
        end

        it 'increments coarse X once, and not Y', :aggregate_failures do
          expect(scroll_registers).to have_received(:increment_coarse_x).once
          expect(scroll_registers).not_to have_received(:increment_y)
        end
      end

      # Two tiles run whole on line 100, then the same two tiles in ranges that never cover a whole tile on line 101,
      # each from the same state: dots 321-337 of the line before load tiles A and B (their 16 shifts leave nothing of
      # what came before), and dot 9 reloads tile C. Fine X 5 mixes each tile on screen with the next, and a sprite
      # covers columns 4-7, so every pixel's composition is exercised.
      context 'and fine X is not 0' do
        let(:background_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }
        let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }

        before do
          allow(schedule).to receive(:line).and_return(Ruby::Nes::Ppu::RenderSchedule::VISIBLE_LINE)
          allow(clock).to receive(:elapsed_dots).and_return(0)
          allow(scroll_registers).to receive(:fine_x).and_return(5)
          allow(fetcher).to receive(:pattern_low).and_return(0b1100_1010, 0b1011_0001, 0b0101_0101) # A, B, C
          allow(fetcher).to receive(:pattern_high).and_return(0b0110_0011, 0b0001_1110, 0b1110_0000)
          allow(fetcher).to receive(:palette).and_return(0b10, 0b11, 0b01)
          sprite_line.place(4, 0b1111_0000, 0x00, 0b0000_0001, false)
          renderer.run_dots(99, 321, 337)
          renderer.run_dots(100, 1, 16)
          allow(fetcher).to receive(:pattern_low).and_return(0b1100_1010, 0b1011_0001, 0b0101_0101)
          allow(fetcher).to receive(:pattern_high).and_return(0b0110_0011, 0b0001_1110, 0b1110_0000)
          allow(fetcher).to receive(:palette).and_return(0b10, 0b11, 0b01)
          renderer.run_dots(100, 321, 337)
          renderer.run_dots(101, 1, 7)
          renderer.run_dots(101, 8, 15)
          renderer.run_dots(101, 16, 16)
        end

        it 'draws the pixels its dots draw one at a time', :aggregate_failures do
          drawn_dot_by_dot = PaletteEntryPicture.entries(picture, row: 101, columns: 0..15)
          expect(PaletteEntryPicture.entries(picture, row: 100, columns: 0..15)).to eq(drawn_dot_by_dot)
          expect(drawn_dot_by_dot).not_to include(nil)
        end
      end

      # The first tile of the line: pattern low 1111 1111 with palette 01, entry $05 wherever the background shows; a
      # sprite pixel at column 2, palette 7 with pattern 01 (entry $1D).
      context 'and the background is hidden in the tile' do
        let(:background_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: false) }
        let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }

        before do
          allow(schedule).to receive(:line).and_return(
            ScheduleLines.build(321 => Ruby::Nes::Ppu::RenderSchedule::RELOAD, 322..329 => Ruby::Nes::Ppu::RenderSchedule::SHIFT),
            Ruby::Nes::Ppu::RenderSchedule::VISIBLE_LINE
          )
          allow(clock).to receive(:elapsed_dots).and_return(5_000, 1_000)
          allow(fetcher).to receive_messages(pattern_low: 0xFF, pattern_high: 0x00, palette: 0b01)
          sprite_line.place(2, 0b1000_0000, 0x00, 0b0000_0011, false)
          renderer.run_dots(99, 321, 329)
          renderer.run_dots(100, 1, 8)
        end

        it 'draws the sprites over the backdrop' do
          expect(PaletteEntryPicture.entries(picture, row: 100, columns: 0..7))
            .to eq([0x00, 0x00, 0x1D, 0x00, 0x00, 0x00, 0x00, 0x00])
        end
      end

      context 'and the sprites are hidden in the tile' do
        let(:background_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }
        let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: false) }

        before do
          allow(schedule).to receive(:line).and_return(
            ScheduleLines.build(321 => Ruby::Nes::Ppu::RenderSchedule::RELOAD, 322..329 => Ruby::Nes::Ppu::RenderSchedule::SHIFT),
            Ruby::Nes::Ppu::RenderSchedule::VISIBLE_LINE
          )
          allow(clock).to receive(:elapsed_dots).and_return(5_000, 1_000)
          allow(fetcher).to receive_messages(pattern_low: 0xFF, pattern_high: 0x00, palette: 0b01)
          sprite_line.place(2, 0b1000_0000, 0x00, 0b0000_0011, false)
          renderer.run_dots(99, 321, 329)
          renderer.run_dots(100, 1, 8)
        end

        it 'draws the background alone' do
          expect(PaletteEntryPicture.entries(picture, row: 100, columns: 0..7)).to eq([0x05] * 8)
        end
      end

      # The line's entries hold a pixel at column 2 (palette 7, pattern 01: entry $1D) its flags leave clear: the
      # renderer trusts the flags, which SpriteLine keeps with the entries (plan 31, decision 1).
      context 'and the sprite line flags no sprite pixel in the tile' do
        let(:background_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }
        let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }

        before do
          allow(schedule).to receive(:line).and_return(
            ScheduleLines.build(321 => Ruby::Nes::Ppu::RenderSchedule::RELOAD, 322..329 => Ruby::Nes::Ppu::RenderSchedule::SHIFT),
            Ruby::Nes::Ppu::RenderSchedule::VISIBLE_LINE
          )
          allow(clock).to receive(:elapsed_dots).and_return(5_000, 1_000)
          allow(fetcher).to receive_messages(pattern_low: 0xFF, pattern_high: 0x00, palette: 0b01)
          allow(sprite_line).to receive(:entries).and_return([0x00, 0x00, 0x1D] + Array.new(253, 0x00))
          renderer.run_dots(99, 321, 329)
          renderer.run_dots(100, 1, 8)
        end

        it 'draws the background alone, even where the entries hold a sprite pixel' do
          expect(PaletteEntryPicture.entries(picture, row: 100, columns: 0..7)).to eq([0x05] * 8)
        end

        it 'never asks the priority multiplexer' do
          expect(multiplexer).not_to have_received(:palette_entry)
        end
      end

      context 'and both layers are opaque at a pixel' do
        let(:background_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }
        let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }

        before do
          allow(schedule).to receive(:line).and_return(
            ScheduleLines.build(321 => Ruby::Nes::Ppu::RenderSchedule::RELOAD, 322..329 => Ruby::Nes::Ppu::RenderSchedule::SHIFT),
            Ruby::Nes::Ppu::RenderSchedule::VISIBLE_LINE
          )
          allow(clock).to receive(:elapsed_dots).and_return(5_000, 1_000)
          allow(fetcher).to receive_messages(pattern_low: 0xFF, pattern_high: 0x00, palette: 0b01)
          sprite_line.place(2, 0b1000_0000, 0x00, 0b0000_0011, false)
          renderer.run_dots(99, 321, 329)
          renderer.run_dots(100, 1, 8)
        end

        it "draws the priority multiplexer's entry there, asking it with both entries", :aggregate_failures do
          expect(PaletteEntryPicture.entries(picture, row: 100, columns: 0..7))
            .to eq([0x05, 0x05, 0x15, 0x05, 0x05, 0x05, 0x05, 0x05])
          expect(multiplexer).to have_received(:palette_entry).with(2, 0x05, 0x1D).once
        end
      end

      # The first tile shows the tile of dots 321-329 (pattern low 1000 0001); the second reloads, on its first dot,
      # the tile the first fetched (0100 0000), which the third shows: its pixel 1, x = 17, is entry $05.
      context 'and it follows a tile of the line' do
        let(:background_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }
        let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }

        before do
          allow(schedule).to receive(:line).and_return(
            ScheduleLines.build(321 => Ruby::Nes::Ppu::RenderSchedule::RELOAD, 322..329 => Ruby::Nes::Ppu::RenderSchedule::SHIFT),
            Ruby::Nes::Ppu::RenderSchedule::VISIBLE_LINE
          )
          allow(clock).to receive(:elapsed_dots).and_return(5_000, 1_000)
          allow(fetcher).to receive(:pattern_low).and_return(0b1000_0001, 0b0100_0000)
          allow(fetcher).to receive_messages(pattern_high: 0x00, palette: 0b01)
          renderer.run_dots(99, 321, 329)
          renderer.run_dots(100, 1, 24)
        end

        it 'reloads the shifters with the tile fetched before it', :aggregate_failures do
          expect(PaletteEntryPicture.entries(picture, row: 100, columns: 16..18)).to eq([0x00, 0x05, 0x00])
        end
      end

      context 'and it is the one the sprite evaluation starts on' do
        let(:background_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }
        let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }

        before do
          allow(schedule).to receive(:line).with(100).and_return(Ruby::Nes::Ppu::RenderSchedule::VISIBLE_LINE)
          allow(clock).to receive(:elapsed_dots).and_return(1_065)
          allow(fetcher).to receive_messages(pattern_low: 0x00, pattern_high: 0x00, palette: 0b00)
          allow(sprite_renderer).to receive(:evaluate)
          renderer.run_dots(100, 65, 72)
        end

        it "tells the sprite renderer to evaluate the scanline from the tile's first dot" do
          expect(sprite_renderer).to have_received(:evaluate).with(100, 1_065)
        end
      end

      context 'and it is the last of the line' do
        let(:background_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }
        let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }

        before do
          allow(schedule).to receive(:line).with(100).and_return(Ruby::Nes::Ppu::RenderSchedule::VISIBLE_LINE)
          allow(clock).to receive(:elapsed_dots).and_return(1_000)
          allow(fetcher).to receive_messages(pattern_low: 0x00, pattern_high: 0x00, palette: 0b00)
          renderer.run_dots(100, 249, 256)
        end

        it 'increments coarse X and then Y', :aggregate_failures do
          expect(scroll_registers).to have_received(:increment_coarse_x).once.ordered
          expect(scroll_registers).to have_received(:increment_y).once.ordered
        end
      end
    end

    context 'when the range ends inside a tile' do
      subject(:renderer) do
        described_class.new(
          scroll_registers:,
          fetcher:,
          picture:,
          sprite_renderer:,
          multiplexer:,
          schedule:,
          background_visibility:,
          sprite_visibility:
        )
      end

      let(:schedule) do
        instance_double(Ruby::Nes::Ppu::RenderSchedule, line: Ruby::Nes::Ppu::RenderSchedule::VISIBLE_LINE)
      end
      let(:background_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }
      let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }

      before { renderer.run_dots(100, 1, 4) }

      it 'runs only the dots it reaches', :aggregate_failures do
        expect(PaletteEntryPicture.entries(picture, row: 100, columns: 0..4)).to eq([0x00, 0x00, 0x00, 0x00, nil])
        expect(fetcher).to have_received(:fetch_nametable_byte)
        expect(fetcher).to have_received(:fetch_attribute)
        expect(fetcher).not_to have_received(:fetch_pattern_low)
        expect(scroll_registers).not_to have_received(:increment_coarse_x)
      end
    end

    # A visible line's sprite slot runs whole when the range reaches its last dot: the dot's own steps only where it has
    # more than the slot's (257), then the sprite renderer runs the slot (plan 31, decisions 2 and 3).
    context 'when the range covers a whole slot' do
      subject(:renderer) do
        described_class.new(scroll_registers:, fetcher:, picture:, sprite_renderer:, multiplexer:, schedule:, clock:)
      end

      let(:schedule) do
        instance_double(Ruby::Nes::Ppu::RenderSchedule, line: Ruby::Nes::Ppu::RenderSchedule::VISIBLE_LINE)
      end
      let(:clock) { instance_double(Ruby::Nes::Ppu::DotClock, elapsed_dots: 1_000, :elapsed_dots= => nil) }

      context "and its first dot has steps besides the slot's" do
        before do
          allow(sprite_renderer).to receive_messages(run_steps: nil, run_slot: nil)
          allow(fetcher).to receive_messages(pattern_low: 0x00, pattern_high: 0x00, palette: 0b00)
          renderer.run_dots(100, 257, 264)
        end

        it 'runs them, then tells the sprite renderer to run the slot from its dot and count', :aggregate_failures do
          expect(scroll_registers).to have_received(:copy_horizontal_position).ordered
          expect(sprite_renderer).to have_received(:run_steps)
            .with(Ruby::Nes::Ppu::RenderSchedule::VISIBLE_LINE[257], 100, 257)
            .ordered
          expect(sprite_renderer).to have_received(:run_slot).with(100, 257, 1_000).ordered
        end
      end

      context "and its first dot has only the slot's steps" do
        before do
          allow(sprite_renderer).to receive_messages(run_steps: nil, run_slot: nil)
          renderer.run_dots(100, 265, 272)
        end

        it 'tells the sprite renderer to run the slot from its dot and count' do
          expect(sprite_renderer).to have_received(:run_slot).with(100, 265, 1_000)
        end

        it 'runs none of its dots one at a time' do
          expect(sprite_renderer).not_to have_received(:run_steps)
        end
      end
    end

    context 'when the range ends inside a slot' do
      subject(:renderer) do
        described_class.new(scroll_registers:, fetcher:, picture:, sprite_renderer:, multiplexer:, schedule:)
      end

      let(:schedule) do
        instance_double(Ruby::Nes::Ppu::RenderSchedule, line: Ruby::Nes::Ppu::RenderSchedule::VISIBLE_LINE)
      end

      before do
        allow(sprite_renderer).to receive_messages(run_steps: nil, run_slot: nil)
        renderer.run_dots(100, 265, 271)
      end

      it 'runs the dots it reaches one at a time', :aggregate_failures do
        expect(sprite_renderer).to have_received(:run_steps).exactly(7).times
        expect(sprite_renderer).not_to have_received(:run_slot)
      end
    end

    # The next line's two tiles run whole when the range reaches their last dot: the reload where the dot has one, the
    # 8 shifts at once, the four fetches on their dots and coarse X, as a whole tile without its pixels (plan 31,
    # decision 5).
    context 'when the range covers a whole next-line tile' do
      subject(:renderer) do
        described_class.new(
          scroll_registers:,
          fetcher:,
          picture:,
          sprite_renderer:,
          multiplexer:,
          schedule:,
          background_visibility:,
          sprite_visibility:,
          clock:
        )
      end

      let(:schedule) do
        instance_double(Ruby::Nes::Ppu::RenderSchedule, line: Ruby::Nes::Ppu::RenderSchedule::VISIBLE_LINE)
      end
      let(:background_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }
      let(:sprite_visibility) { Ruby::Nes::Ppu::LayerVisibility.new(enabled: true, left_columns_shown: true) }
      let(:clock) { instance_double(Ruby::Nes::Ppu::DotClock, elapsed_dots: 1_000, :elapsed_dots= => nil) }

      context 'and it is the first, which does not reload' do
        before { renderer.run_dots(99, 321, 328) }

        it 'fetches its four bytes, the clock on the dot of each', :aggregate_failures do
          expect(clock).to have_received(:elapsed_dots=).with(1_000).ordered
          expect(fetcher).to have_received(:fetch_nametable_byte).ordered
          expect(clock).to have_received(:elapsed_dots=).with(1_002).ordered
          expect(fetcher).to have_received(:fetch_attribute).ordered
          expect(clock).to have_received(:elapsed_dots=).with(1_004).ordered
          expect(fetcher).to have_received(:fetch_pattern_low).ordered
          expect(clock).to have_received(:elapsed_dots=).with(1_006).ordered
          expect(fetcher).to have_received(:fetch_pattern_high).ordered
        end

        it 'increments coarse X once' do
          expect(scroll_registers).to have_received(:increment_coarse_x).once
        end
      end

      # Line 100 shows the tiles A and B its line before loaded with dots 321-337 whole; line 101 the same tiles
      # loaded by the same dots in ranges that never cover a whole tile. Dot 9 reloads tile C on both; fine X 5 mixes
      # each tile on screen with the next.
      context 'and it is the second, which reloads' do
        before do
          allow(scroll_registers).to receive(:fine_x).and_return(5)
          allow(fetcher).to receive(:pattern_low).and_return(0b1100_1010, 0b1011_0001, 0b0101_0101) # A, B, C
          allow(fetcher).to receive(:pattern_high).and_return(0b0110_0011, 0b0001_1110, 0b1110_0000)
          allow(fetcher).to receive(:palette).and_return(0b10, 0b11, 0b01)
          renderer.run_dots(99, 321, 337)
          renderer.run_dots(100, 1, 7)
          renderer.run_dots(100, 8, 16)
          allow(fetcher).to receive(:pattern_low).and_return(0b1100_1010, 0b1011_0001, 0b0101_0101)
          allow(fetcher).to receive(:pattern_high).and_return(0b0110_0011, 0b0001_1110, 0b1110_0000)
          allow(fetcher).to receive(:palette).and_return(0b10, 0b11, 0b01)
          renderer.run_dots(100, 321, 324)
          renderer.run_dots(100, 325, 332)
          renderer.run_dots(100, 333, 337)
          renderer.run_dots(101, 1, 7)
          renderer.run_dots(101, 8, 16)
        end

        it 'leaves the shifters as its dots one at a time do', :aggregate_failures do
          loaded_dot_by_dot = PaletteEntryPicture.entries(picture, row: 101, columns: 0..15)
          expect(PaletteEntryPicture.entries(picture, row: 100, columns: 0..15)).to eq(loaded_dot_by_dot)
          expect(loaded_dot_by_dot).not_to include(nil)
        end
      end
    end
  end

  describe '#pattern_table=' do
    subject(:renderer) { described_class.new(scroll_registers:, fetcher:, picture:, sprite_renderer:, multiplexer:) }

    let(:scroll_registers) { instance_double(Ruby::Nes::Ppu::ScrollRegisters) }
    let(:fetcher) { instance_double(Ruby::Nes::Ppu::BackgroundFetcher, :pattern_table= => nil) }
    let(:picture) { instance_double(Ruby::Nes::Ppu::Picture, drawn_frame: [], colours: []) }
    let(:sprite_renderer) { instance_double(Ruby::Nes::Ppu::SpriteRenderer, line_entries: [], occupied_tiles: []) }
    let(:multiplexer) { instance_double(Ruby::Nes::Ppu::PriorityMultiplexer) }

    it 'tells the fetcher' do
      renderer.pattern_table = 0x1000
      expect(fetcher).to have_received(:pattern_table=).with(0x1000)
    end
  end

  describe '#greyscale=' do
    subject(:renderer) { described_class.new(scroll_registers:, fetcher:, picture:, sprite_renderer:, multiplexer:) }

    let(:scroll_registers) { instance_double(Ruby::Nes::Ppu::ScrollRegisters) }
    let(:fetcher) { instance_double(Ruby::Nes::Ppu::BackgroundFetcher) }
    let(:picture) { instance_double(Ruby::Nes::Ppu::Picture, drawn_frame: [], colours: [], :greyscale= => nil) }
    let(:sprite_renderer) { instance_double(Ruby::Nes::Ppu::SpriteRenderer, line_entries: [], occupied_tiles: []) }
    let(:multiplexer) { instance_double(Ruby::Nes::Ppu::PriorityMultiplexer) }

    it 'tells the picture' do
      renderer.greyscale = true
      expect(picture).to have_received(:greyscale=).with(true)
    end
  end

  describe '#emphasis=' do
    subject(:renderer) { described_class.new(scroll_registers:, fetcher:, picture:, sprite_renderer:, multiplexer:) }

    let(:scroll_registers) { instance_double(Ruby::Nes::Ppu::ScrollRegisters) }
    let(:fetcher) { instance_double(Ruby::Nes::Ppu::BackgroundFetcher) }
    let(:picture) { instance_double(Ruby::Nes::Ppu::Picture, drawn_frame: [], colours: [], :emphasis= => nil) }
    let(:sprite_renderer) { instance_double(Ruby::Nes::Ppu::SpriteRenderer, line_entries: [], occupied_tiles: []) }
    let(:multiplexer) { instance_double(Ruby::Nes::Ppu::PriorityMultiplexer) }

    it 'tells the picture' do
      renderer.emphasis = 0xA0
      expect(picture).to have_received(:emphasis=).with(0xA0)
    end
  end

  describe '#complete_picture' do
    subject(:renderer) do
      described_class.new(scroll_registers:, fetcher:, picture:, sprite_renderer:, multiplexer:, schedule:)
    end

    let(:scroll_registers) { instance_double(Ruby::Nes::Ppu::ScrollRegisters, fine_x: 0) }
    let(:fetcher) { instance_double(Ruby::Nes::Ppu::BackgroundFetcher) }
    let(:picture) { PaletteEntryPicture.build }
    let(:sprite_renderer) do
      instance_double(
        Ruby::Nes::Ppu::SpriteRenderer,
        line_entries: Array.new(256, 0),
        occupied_tiles: Array.new(32, false)
      )
    end
    let(:multiplexer) { instance_double(Ruby::Nes::Ppu::PriorityMultiplexer) }
    let(:schedule) do
      instance_double(
        Ruby::Nes::Ppu::RenderSchedule,
        line: ScheduleLines.build(10 => Ruby::Nes::Ppu::RenderSchedule::PIXEL)
      )
    end

    before do
      renderer.run_dots(239, 10, 10)
      renderer.complete_picture
      renderer.run_dots(238, 10, 10)
    end

    it 'publishes the frame drawn' do
      expect(picture.frame_buffer[(239 * 256) + 9]).to eq(PaletteEntryPicture::COLOUR_OFFSET)
    end

    it "draws the next pixels into the picture's new drawn frame" do
      expect(PaletteEntryPicture.entries(picture, row: 238, columns: [9])).to eq([0x00])
    end
  end

  describe '#background_enabled=' do
    subject(:renderer) do
      described_class.new(scroll_registers:, fetcher:, picture:, sprite_renderer:, multiplexer:, background_visibility:)
    end

    let(:scroll_registers) { instance_double(Ruby::Nes::Ppu::ScrollRegisters) }
    let(:fetcher) { instance_double(Ruby::Nes::Ppu::BackgroundFetcher) }
    let(:picture) { instance_double(Ruby::Nes::Ppu::Picture, drawn_frame: [], colours: []) }
    let(:sprite_renderer) { instance_double(Ruby::Nes::Ppu::SpriteRenderer, line_entries: [], occupied_tiles: []) }
    let(:multiplexer) { instance_double(Ruby::Nes::Ppu::PriorityMultiplexer) }
    let(:background_visibility) { instance_double(Ruby::Nes::Ppu::LayerVisibility, :enabled= => nil) }

    it 'tells the visibility' do
      renderer.background_enabled = true
      expect(background_visibility).to have_received(:enabled=).with(true)
    end
  end

  describe '#background_left_columns_shown=' do
    subject(:renderer) do
      described_class.new(scroll_registers:, fetcher:, picture:, sprite_renderer:, multiplexer:, background_visibility:)
    end

    let(:scroll_registers) { instance_double(Ruby::Nes::Ppu::ScrollRegisters) }
    let(:fetcher) { instance_double(Ruby::Nes::Ppu::BackgroundFetcher) }
    let(:picture) { instance_double(Ruby::Nes::Ppu::Picture, drawn_frame: [], colours: []) }
    let(:sprite_renderer) { instance_double(Ruby::Nes::Ppu::SpriteRenderer, line_entries: [], occupied_tiles: []) }
    let(:multiplexer) { instance_double(Ruby::Nes::Ppu::PriorityMultiplexer) }
    let(:background_visibility) { instance_double(Ruby::Nes::Ppu::LayerVisibility, :left_columns_shown= => nil) }

    it 'tells the visibility' do
      renderer.background_left_columns_shown = true
      expect(background_visibility).to have_received(:left_columns_shown=).with(true)
    end
  end

  describe '#sprites_enabled=' do
    subject(:renderer) do
      described_class.new(scroll_registers:, fetcher:, picture:, sprite_renderer:, multiplexer:, sprite_visibility:)
    end

    let(:scroll_registers) { instance_double(Ruby::Nes::Ppu::ScrollRegisters) }
    let(:fetcher) { instance_double(Ruby::Nes::Ppu::BackgroundFetcher) }
    let(:picture) { instance_double(Ruby::Nes::Ppu::Picture, drawn_frame: [], colours: []) }
    let(:sprite_renderer) { instance_double(Ruby::Nes::Ppu::SpriteRenderer, line_entries: [], occupied_tiles: []) }
    let(:multiplexer) { instance_double(Ruby::Nes::Ppu::PriorityMultiplexer) }
    let(:sprite_visibility) { instance_double(Ruby::Nes::Ppu::LayerVisibility, :enabled= => nil) }

    it "tells the sprites' visibility" do
      renderer.sprites_enabled = true
      expect(sprite_visibility).to have_received(:enabled=).with(true)
    end
  end

  describe '#sprite_left_columns_shown=' do
    subject(:renderer) do
      described_class.new(scroll_registers:, fetcher:, picture:, sprite_renderer:, multiplexer:, sprite_visibility:)
    end

    let(:scroll_registers) { instance_double(Ruby::Nes::Ppu::ScrollRegisters) }
    let(:fetcher) { instance_double(Ruby::Nes::Ppu::BackgroundFetcher) }
    let(:picture) { instance_double(Ruby::Nes::Ppu::Picture, drawn_frame: [], colours: []) }
    let(:sprite_renderer) { instance_double(Ruby::Nes::Ppu::SpriteRenderer, line_entries: [], occupied_tiles: []) }
    let(:multiplexer) { instance_double(Ruby::Nes::Ppu::PriorityMultiplexer) }
    let(:sprite_visibility) { instance_double(Ruby::Nes::Ppu::LayerVisibility, :left_columns_shown= => nil) }

    it "tells the sprites' visibility" do
      renderer.sprite_left_columns_shown = true
      expect(sprite_visibility).to have_received(:left_columns_shown=).with(true)
    end
  end

  describe '#rendering_enabled=' do
    subject(:renderer) do
      described_class.new(scroll_registers:, fetcher:, picture:, sprite_renderer:, multiplexer:, schedule:)
    end

    let(:scroll_registers) { instance_double(Ruby::Nes::Ppu::ScrollRegisters) }
    let(:fetcher) { instance_double(Ruby::Nes::Ppu::BackgroundFetcher) }
    let(:picture) { instance_double(Ruby::Nes::Ppu::Picture, drawn_frame: [], colours: []) }
    let(:sprite_renderer) { instance_double(Ruby::Nes::Ppu::SpriteRenderer, line_entries: [], occupied_tiles: []) }
    let(:multiplexer) { instance_double(Ruby::Nes::Ppu::PriorityMultiplexer) }
    let(:schedule) { instance_double(Ruby::Nes::Ppu::RenderSchedule, :rendering_enabled= => nil) }

    it 'tells the schedule' do
      renderer.rendering_enabled = true
      expect(schedule).to have_received(:rendering_enabled=).with(true)
    end
  end

  describe '#frame_buffer' do
    subject(:renderer) { described_class.new(scroll_registers:, fetcher:, picture:, sprite_renderer:, multiplexer:) }

    let(:scroll_registers) { instance_double(Ruby::Nes::Ppu::ScrollRegisters) }
    let(:fetcher) { instance_double(Ruby::Nes::Ppu::BackgroundFetcher) }
    let(:picture) { instance_double(Ruby::Nes::Ppu::Picture, drawn_frame: [], colours: [], frame_buffer: [0x0F] * 4) }
    let(:sprite_renderer) { instance_double(Ruby::Nes::Ppu::SpriteRenderer, line_entries: [], occupied_tiles: []) }
    let(:multiplexer) { instance_double(Ruby::Nes::Ppu::PriorityMultiplexer) }

    it "is the picture's" do
      expect(renderer.frame_buffer).to eq([0x0F] * 4)
    end
  end
end
