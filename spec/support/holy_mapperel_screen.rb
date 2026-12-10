# frozen_string_literal: true

# Draws a line of text on nametable 0 the way Holy Mapperel's font has it: the letters A-Z as tiles $01-$1A, everything
# else at its ASCII code. Written through the console's PPU bus, at NametableText's addresses.
#
#   HolyMapperelScreen.write(console, row: 8, text: '  DETAILED TEST RESULT: 0000')
module HolyMapperelScreen
  def self.write(console, row:, text:)
    text.each_char.with_index do |character, column|
      tile = character.match?(/[A-Z]/) ? character.ord - HolyMapperel::Report::LETTER_OFFSET : character.ord
      console.ppu_bus.write(NametableText.address(row:, column:), tile)
    end
  end
end
