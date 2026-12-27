# frozen_string_literal: true

require 'json'

module FrameBenchmark
  # `bench/frame.rb`: plays the ROM with the input script and audio at the window's sample rate, and prints the
  # measurement as one JSON line. ROMs given with --before are played first in the same process, each in a console of
  # its own, untimed: the JIT then meets several boards, as after the ROM browser's previews (plan 53).
  class CommandLine
    MISSING_ROM = 'Local ROM absent (%<path>s): place a dump of your own cartridge there (never committed)'

    def initialize(arguments, output: $stdout)
      @arguments = arguments
      @output = output
    end

    def run
      options = Options.parse(@arguments)
      [*options.earlier_roms, options.rom].each { |path| ensure_present(path) }
      play_earlier_roms(options)
      workload = Workload.from_files(rom: options.rom, input: options.input)
      summary = session(options, workload).measure
      @output.puts(JSON.generate(Measurement.to_h(summary, workload)))
    end

    private

    def ensure_present(path)
      raise MissingRom, format(MISSING_ROM, path:) unless File.exist?(path)
    end

    def play_earlier_roms(options)
      options.earlier_roms.each do |rom|
        Workload.from_files(rom:, input: options.input).run(frames: options.earlier_frames)
      end
    end

    def session(options, workload)
      Session.new(
        workload:,
        warm_up_frames: options.warm_up_frames,
        frames_per_run: options.frames_per_run,
        measured_runs: options.measured_runs
      )
    end
  end
end
