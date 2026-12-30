# frozen_string_literal: true

require 'open3'
require 'tempfile'

require_relative '../bench/benchmark_machine'

RSpec.describe BenchmarkMachine do
  describe '.name' do
    context 'when there is no /proc/cpuinfo' do
      let(:cpuinfo) { '/nonexistent/cpuinfo' }

      context 'and sysctl is not installed' do
        before { allow(Open3).to receive(:capture3).and_raise(Errno::ENOENT) }

        it 'is the host' do
          expect(described_class.name(cpuinfo:, host: 'x86_64-pc-linux')).to eq('x86_64-pc-linux')
        end
      end

      context 'and sysctl knows no processor name' do
        before { allow(Open3).to receive(:capture3).and_return(['', 'cannot stat', nil]) }

        it 'is the host' do
          expect(described_class.name(cpuinfo:, host: 'x86_64-pc-linux')).to eq('x86_64-pc-linux')
        end
      end

      context 'and sysctl names the processor' do
        before do
          allow(Open3)
            .to receive(:capture3)
            .with('sysctl', '-n', 'machdep.cpu.brand_string')
            .and_return(["Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz\n", '', nil])
        end

        it "is the processor's name" do
          expect(described_class.name(cpuinfo:, host: 'x86_64-darwin24'))
            .to eq('Intel(R) Core(TM) i5-8257U CPU @ 1.40GHz')
        end
      end
    end

    context 'when there is a /proc/cpuinfo' do
      let(:cpuinfo_file) do
        Tempfile.create('cpuinfo').tap do |file|
          file.write(content)
          file.close
        end
      end
      let(:cpuinfo) { cpuinfo_file.path }

      after { File.delete(cpuinfo) }

      context 'but it names no processor' do
        let(:content) { "processor\t: 0\nCPU implementer\t: 0x41\n" }

        before { allow(Open3).to receive(:capture3).and_return(['', 'cannot stat', nil]) }

        it 'is the host' do
          expect(described_class.name(cpuinfo:, host: 'aarch64-linux')).to eq('aarch64-linux')
        end
      end

      context 'and it names the processor of each core' do
        let(:content) do
          <<~CPUINFO
            processor\t: 0
            model name\t: 11th Gen Intel(R) Core(TM) i7-1185G7 @ 3.00GHz
            processor\t: 1
            model name\t: 11th Gen Intel(R) Core(TM) i7-1185G7 @ 3.00GHz
          CPUINFO
        end

        it "is the processor's name, once" do
          expect(described_class.name(cpuinfo:, host: 'x86_64-pc-linux'))
            .to eq('11th Gen Intel(R) Core(TM) i7-1185G7 @ 3.00GHz')
        end
      end
    end
  end
end
