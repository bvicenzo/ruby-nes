# frozen_string_literal: true

require 'fileutils'

module SpinelBenchmark
  # A dated release of the Spinel compiler (https://github.com/matz/spinel/releases), in a directory of its own under
  # `root`. Its name is checked as it is made: `rake spinel:fetch` deletes that directory before it builds.
  Release = Data.define(:name, :root) do
    def initialize(name:, root: SpinelBenchmark::Release::ROOT)
      unless SpinelBenchmark::Release::DATED_TAG.match?(name)
        pinned = SpinelBenchmark::Release::PINNED
        raise InvalidRelease, "#{name.inspect} is not a Spinel release (such as #{pinned})"
      end

      super
    end

    # The releases under `root` whose build finished, from the oldest to the newest.
    def self.built(root: SpinelBenchmark::Release::ROOT)
      return [] unless Dir.exist?(root)

      Dir
        .children(root)
        .grep(SpinelBenchmark::Release::DATED_TAG)
        .map { |name| new(name:, root:) }
        .select(&:built?)
        .sort_by(&:date)
    end

    def archive_url = "https://github.com/matz/spinel/releases/download/#{name}/spinel-#{name}.tar.xz"

    def directory = File.join(root, name)

    def compiler = File.join(directory, 'bin', 'spinel')

    # The build writes the compiler before the libraries a compiled program is linked with, so the compiler's presence
    # doesn't tell a finished build from one that stopped: the marker does.
    def built? = File.exist?(build_marker)

    def finish_build = FileUtils.touch(build_marker)

    # The year, month and day, and the number of a later release of that day: Array's order is the releases'.
    def date = name.split('.').map(&:to_i)

    private

    def build_marker = File.join(directory, '.ruby-nes-built')
  end

  Release::ROOT = File.expand_path('../../tmp/spinel', __dir__)
  # The release the experiment is run with (plan 54, decision 1).
  Release::PINNED = '2026.12.22.1'
  Release::DATED_TAG = /\A\d{4}\.\d{2}\.\d{2}(\.\d+)?\z/
end
