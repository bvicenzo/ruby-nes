# frozen_string_literal: true

module SpinelBenchmark
  # A way of compiling the programs of spinel/: a release under one of the sets of flags of FLAG_SETS.
  Build = Data.define(:release, :flag_set) do
    # Every release under every set of flags, a release at a time.
    def self.every(releases)
      releases.product(SpinelBenchmark::Build::FLAG_SETS.keys).map { |release, flag_set| new(release:, flag_set:) }
    end

    # The row of the report's table.
    def name
      return "spinel #{release.name}" if flag_set == SpinelBenchmark::Build::DEFAULT

      "spinel #{release.name} + #{flag_set}"
    end

    def command(program, binary:)
      [release.compiler, program, '-o', binary, *SpinelBenchmark::Build::FLAG_SETS.fetch(flag_set)]
    end

    # The path of a program's binary, which no other build shares.
    def binary(program, directory:)
      File.join(directory, [program, release.name, *flag_set.downcase.scan(/\w+/)].join('-'))
    end
  end

  Build::DEFAULT = 'default'
  # Without the type seeds of spinel/sig, with them, and with them and integers that wrap instead of raising (plan 26).
  Build::SEEDS = ['--rbs', File.expand_path('../../spinel/sig', __dir__)].freeze
  Build::FLAG_SETS = {
    Build::DEFAULT => [],
    'RBS' => Build::SEEDS,
    'RBS, wrap' => [*Build::SEEDS, '--int-overflow=wrap']
  }.freeze
end
