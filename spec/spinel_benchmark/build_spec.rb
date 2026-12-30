# frozen_string_literal: true

require_relative '../../bench/spinel_benchmark'

RSpec.describe SpinelBenchmark::Build do
  describe '#name' do
    subject(:build) { described_class.new(release:, flag_set:) }

    let(:release) { SpinelBenchmark::Release.new(name: '2026.12.22.1') }

    context 'when it takes the default flags' do
      let(:flag_set) { 'default' }

      it 'is the release alone' do
        expect(build.name).to eq('spinel 2026.12.22.1')
      end
    end

    context 'when it takes the type seeds' do
      let(:flag_set) { 'RBS' }

      it 'is the release and its flag set' do
        expect(build.name).to eq('spinel 2026.12.22.1 + RBS')
      end
    end

    context 'when it takes the type seeds and wrapping integers' do
      let(:flag_set) { 'RBS, wrap' }

      it 'is the release and its flag set' do
        expect(build.name).to eq('spinel 2026.12.22.1 + RBS, wrap')
      end
    end
  end

  describe '#command' do
    subject(:build) { described_class.new(release:, flag_set:) }

    let(:release) { SpinelBenchmark::Release.new(name: '2026.12.22.1', root: '/spinel') }

    context 'when it takes the default flags' do
      let(:flag_set) { 'default' }

      it 'compiles the program into the binary' do
        expect(build.command('spinel/cpu.rb', binary: 'out/cpu'))
          .to eq(['/spinel/2026.12.22.1/bin/spinel', 'spinel/cpu.rb', '-o', 'out/cpu'])
      end
    end

    context 'when it takes flags' do
      let(:flag_set) { 'RBS, wrap' }

      it 'compiles the program into the binary under them' do
        signatures = File.expand_path('../../spinel/sig', __dir__)

        expect(build.command('spinel/cpu.rb', binary: 'out/cpu')).to eq(
          [
            '/spinel/2026.12.22.1/bin/spinel',
            'spinel/cpu.rb',
            '-o',
            'out/cpu',
            '--rbs',
            signatures,
            '--int-overflow=wrap'
          ]
        )
      end
    end
  end

  describe '#binary' do
    subject(:build) { described_class.new(release:, flag_set: 'RBS') }

    let(:release) { SpinelBenchmark::Release.new(name: '2026.12.22.1') }

    context 'when another build of the release compiles the same program' do
      let(:wrapping_build) { described_class.new(release:, flag_set: 'RBS, wrap') }

      it 'is a file of its own' do
        expect([build.binary('cpu', directory: 'out'), wrapping_build.binary('cpu', directory: 'out')])
          .to eq(['out/cpu-2026.12.22.1-rbs', 'out/cpu-2026.12.22.1-rbs-wrap'])
      end
    end

    context 'when the same build of another release compiles the same program' do
      let(:older_release) { SpinelBenchmark::Release.new(name: '2026.10.25') }
      let(:older_build) { described_class.new(release: older_release, flag_set: 'RBS') }

      it 'is a file of its own' do
        expect([build.binary('cpu', directory: 'out'), older_build.binary('cpu', directory: 'out')])
          .to eq(['out/cpu-2026.12.22.1-rbs', 'out/cpu-2026.10.25-rbs'])
      end
    end

    context 'when it compiles another program' do
      it 'is a file of its own' do
        expect([build.binary('cpu', directory: 'out'), build.binary('frames', directory: 'out')])
          .to eq(['out/cpu-2026.12.22.1-rbs', 'out/frames-2026.12.22.1-rbs'])
      end
    end
  end

  describe '.every' do
    context 'when there is no release' do
      it 'is empty' do
        expect(described_class.every([])).to eq([])
      end
    end

    context 'when there are several releases' do
      let(:older) { SpinelBenchmark::Release.new(name: '2026.10.25') }
      let(:newer) { SpinelBenchmark::Release.new(name: '2026.12.22.1') }

      it "gives each release's builds in turn, from the default flags to all of them" do
        expect(described_class.every([older, newer]).map(&:name)).to eq(
          [
            'spinel 2026.10.25',
            'spinel 2026.10.25 + RBS',
            'spinel 2026.10.25 + RBS, wrap',
            'spinel 2026.12.22.1',
            'spinel 2026.12.22.1 + RBS',
            'spinel 2026.12.22.1 + RBS, wrap'
          ]
        )
      end
    end
  end
end
