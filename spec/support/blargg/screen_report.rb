# frozen_string_literal: true

require_relative '../nametable_text'

module Blargg
  # What a ROM built with blargg's older shell (cpu_dummy_reads) reports. It writes nothing at $6000: its text console
  # draws on nametable 0 with tiles whose numbers are ASCII codes (console.s fills the nametable with $20, the space),
  # and the program ends with a line "Passed", "Failed" or "Error <code>" (shell.inc's exit, testing.s's
  # tests_passed), then loops forever. A line only reaches the nametable whole, when its newline flushes it, so a
  # result line on screen means the run is over. Same interface as Report, for Runner; read through NametableText, its
  # tiles as ASCII codes.
  class ScreenReport
    # The suites of the manifest that report this way.
    SUITES = %w[cpu_dummy_reads/].freeze
    PASSED_LINE = 'Passed'
    FAILED_LINE = 'Failed'
    ERROR_LINE = /\AError (?<code>\d+)\z/
    PASSED = 0
    FAILED = 1

    def initialize(console)
      @nametable = NametableText.new(console, &:chr)
    end

    # :running or :finished.
    def state = code ? :finished : :running

    # 0 for passed, 1 for failed, the code of an error; nil until a result is on screen.
    def code
      lines.each do |line|
        return PASSED if line == PASSED_LINE
        return FAILED if line == FAILED_LINE

        error = ERROR_LINE.match(line)
        return Integer(error[:code], 10) if error
      end
      nil
    end

    # The rows with text, without their margins, one per line.
    def text = lines.join("\n")

    private

    def lines = @nametable.lines
  end
end
