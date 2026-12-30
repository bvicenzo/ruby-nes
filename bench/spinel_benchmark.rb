# frozen_string_literal: true

# What `rake spinel:fetch` and `rake bench:spinel` work with (plans 26 and 54): the releases of the Spinel compiler
# built under tmp/spinel, and the ways each one compiles the programs of spinel/.
module SpinelBenchmark
  class Error < StandardError; end

  class InvalidRelease < Error; end
end

require_relative 'spinel_benchmark/release'
require_relative 'spinel_benchmark/build'
