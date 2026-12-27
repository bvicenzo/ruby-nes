# frozen_string_literal: true

require 'optparse'

module FrameBenchmark
  # The command line's options. The defaults play Super Mario Bros. 3 into world 1-1 (plan 25, decision 2), with no
  # other ROM played in the process before it (`earlier_roms`, `earlier_frames` of each; plan 53).
  Options = Data.define(
    :rom,
    :input,
    :earlier_roms,
    :earlier_frames,
    :warm_up_frames,
    :frames_per_run,
    :measured_runs
  ) do
    def self.parse(arguments)
      options = FrameBenchmark::Options::DEFAULTS.dup
      parser(options).parse(arguments)
      new(**options)
    end

    def self.parser(options)
      OptionParser.new do |parser|
        parser.banner = 'Usage: ruby [--yjit | --zjit] bench/frame.rb [options]'
        add_files(parser, options)
        add_count(parser, '--before-frames', 'Frames of each ROM played first') do |count|
          options[:earlier_frames] = count
        end
        add_count(parser, '--warm-up-frames', 'Untimed frames first', minimum: 0) do |count|
          options[:warm_up_frames] = count
        end
        add_count(parser, '--frames', 'Frames per measured run') { |count| options[:frames_per_run] = count }
        add_count(parser, '--runs', 'Measured runs') { |count| options[:measured_runs] = count }
      end
    end
    private_class_method :parser

    def self.add_files(parser, options)
      parser.on('--rom PATH', 'The ROM to play') { |path| options[:rom] = path }
      parser.on('--input PATH', 'The input script (YAML)') { |path| options[:input] = path }
      parser.on('--before PATH', 'A ROM to play first, untimed (repeatable, in order)') do |path|
        options[:earlier_roms] += [path]
      end
    end
    private_class_method :add_files

    # Yields the option's count, once checked.
    def self.add_count(parser, option, description, minimum: 1)
      parser.on("#{option} COUNT", Integer, description) { |count| yield at_least(count, minimum:, option:) }
    end
    private_class_method :add_count

    def self.at_least(count, minimum:, option:)
      return count if count >= minimum

      raise OptionParser::InvalidArgument, "#{option} #{count} (at least #{minimum})"
    end
    private_class_method :at_least
  end

  Options::DEFAULTS = {
    rom: File.expand_path('../../roms/smb3.nes', __dir__),
    input: File.expand_path('../../spec/fixtures/smb3_world_1_1.yml', __dir__),
    earlier_roms: [].freeze,
    earlier_frames: 700,
    warm_up_frames: 1200,
    frames_per_run: 60,
    measured_runs: 5
  }.freeze
end
