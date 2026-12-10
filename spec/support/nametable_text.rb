# frozen_string_literal: true

# The text a test ROM draws on nametable 0, 30 rows of 32 tiles (https://www.nesdev.org/wiki/PPU_nametables), each tile
# read as a character by the ROM's font. Read through the console's PPU bus, with no side effect. Blargg::ScreenReport
# and HolyMapperel::Report read their results through it.
class NametableText
  START = 0x2000
  COLUMNS = 32
  ROWS = 30

  # The PPU address of a tile of nametable 0.
  def self.address(row:, column:) = START + (row * COLUMNS) + column

  # font: turns a tile number into its character.
  def initialize(console, &font)
    @ppu_bus = console.ppu_bus
    @font = font
  end

  # The rows with text, one string each, without the spaces around the text and the zero tiles of a nametable nothing
  # drew on.
  def lines = Array.new(ROWS) { |row| row_text(row) }.reject(&:empty?)

  private

  def row_text(row)
    Array.new(COLUMNS) { |column| @font.call(@ppu_bus.read(self.class.address(row:, column:))) }.join.strip
  end
end
