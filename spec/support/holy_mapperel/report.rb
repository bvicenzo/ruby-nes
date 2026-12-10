# frozen_string_literal: true

require_relative '../nametable_text'

module HolyMapperel
  # What a Holy Mapperel ROM reports. It writes nothing for a program to read: it draws its results on nametable 0, top
  # to bottom over a few frames, in a font with the letters A-Z at tiles $01-$1A and the rest at ASCII codes. The
  # results are the board it detected ("002 UNROM"), the PRG ROM, PRG RAM and CHR sizes, and "DETAILED TEST RESULT: "
  # with "4 digits: WRAM, PRG ROM, IRQ, and CHR ROM/RAM. Zero is normal" (its README): two bytes printed in hexadecimal
  # (src/main.s's puthex, whose A-F are the letters' tiles), which start as $C0 $DE, so "C0DE" when a test never writes
  # them. The line with its four digits on screen means the lines above it are too: the run is over for
  # Blargg::Runner. Read through NametableText.
  class Report
    # The manifest's folder of Holy Mapperel's ROMs.
    SUITES = %w[release-0.02/].freeze
    LETTER_TILES = (0x01..0x1A)
    # Tile $01 is 'A' (ASCII $41).
    LETTER_OFFSET = 0x40
    RESULT_LINE = /\ADETAILED TEST RESULT: (?<digits>\h{4})\z/
    PASSED = '0000'

    def initialize(console)
      @nametable = NametableText.new(console) { |tile| character(tile) }
    end

    # :running or :finished.
    def state = code ? :finished : :running

    # The four hexadecimal digits of the detailed result, '0000' when every test passed; nil until the line shows them
    # all.
    def code
      lines.each do |line|
        result = RESULT_LINE.match(line)
        return result[:digits] if result
      end
      nil
    end

    # The rows with text, without their margins, one per line.
    def text = lines.join("\n")

    private

    def lines = @nametable.lines

    def character(tile) = LETTER_TILES.cover?(tile) ? (tile + LETTER_OFFSET).chr : tile.chr
  end
end
