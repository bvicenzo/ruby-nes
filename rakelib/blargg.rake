# frozen_string_literal: true

namespace :blargg do
  # The 2005 suites report through $F8 (Blargg::LegacyReport), cpu_dummy_reads on screen (Blargg::ScreenReport),
  # Holy Mapperel on screen too (HolyMapperel::Report, its four digits as the code), the others through $6000
  # (Blargg::Report).
  desc 'Run a blargg test ROM of the manifest and print its result: rake blargg:run[<path>,<frame limit>]'
  task :run, [:rom, :frame_limit] do |_task, arguments|
    # Loaded here, not at the top: other rake tasks (build, rubocop) must not depend on the emulator loading.
    require_relative '../lib/ruby/nes'
    require_relative '../spec/support/hex_dump'
    require_relative '../spec/support/test_roms'
    require_relative '../spec/support/blargg'
    require_relative '../spec/support/holy_mapperel'

    rom = arguments[:rom] or abort 'Give the ROM path of the manifest: rake blargg:run[<path>]'
    requirement = TestRoms.requirement
    unavailable_reason = requirement.skip_reason([rom])
    abort unavailable_reason if unavailable_reason

    console = Ruby::Nes::Console.new(Ruby::Nes::Cartridge::Loader.from_file(requirement.path_of(rom)))
    frame_limit = Integer(arguments[:frame_limit] || Blargg::Runner::FRAME_LIMIT)
    started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    report =
      if Blargg::LegacyReport::SUITES.any? { |suite| rom.start_with?(suite) }
        Blargg::LegacyReport.new(console)
      elsif Blargg::ScreenReport::SUITES.any? { |suite| rom.start_with?(suite) }
        Blargg::ScreenReport.new(console)
      elsif HolyMapperel::Report::SUITES.any? { |suite| rom.start_with?(suite) }
        HolyMapperel::Report.new(console)
      else
        Blargg::Report.new(console.cpu_bus)
      end
    outcome = Blargg::Runner.new(console, frame_limit:, report:).run
    seconds = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at

    summary = format(
      '%<rom>s: %<state>s, code %<code>s, %<frames>d frames in %<seconds>.1f s',
      rom:,
      state: outcome.state,
      # The screen reports have no code until their result is on screen; Holy Mapperel's is a String of four hex digits.
      code: outcome.code.is_a?(Integer) ? format('$%02X', outcome.code) : outcome.code || 'none',
      frames: outcome.frames,
      seconds:
    )
    puts summary, outcome.text
  end
end
