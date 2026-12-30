# frozen_string_literal: true

require 'open3'
require 'rbconfig'

# The machine a report of docs/benchmarks.md is headed by: its processor, as Linux or macOS names it, or the host Ruby
# was built for where neither does (Linux on ARM gives no model name).
module BenchmarkMachine
  MODEL_NAME = /^model name\s*:\s*(.+)$/

  def self.name(cpuinfo: '/proc/cpuinfo', host: RbConfig::CONFIG['host'])
    linux_processor(cpuinfo) || macos_processor || host
  end

  def self.linux_processor(cpuinfo)
    File.read(cpuinfo)[MODEL_NAME, 1] if File.exist?(cpuinfo)
  end
  private_class_method :linux_processor

  def self.macos_processor
    output, = Open3.capture3('sysctl', '-n', 'machdep.cpu.brand_string')
    brand = output.strip
    brand unless brand.empty?
  rescue Errno::ENOENT
    nil
  end
  private_class_method :macos_processor
end
