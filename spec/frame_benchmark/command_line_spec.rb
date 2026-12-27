# frozen_string_literal: true

require_relative '../../bench/frame_benchmark'

require 'json'
require 'stringio'
require 'tempfile'

RSpec.describe FrameBenchmark::CommandLine do
  describe '#run' do
    context 'when the ROM does not exist' do
      subject(:command_line) { described_class.new(['--rom', 'roms/absent.nes'], output: StringIO.new) }

      it 'raises MissingRom naming it and where a dump goes' do
        expect { command_line.run }.to raise_error(
          FrameBenchmark::MissingRom,
          'Local ROM absent (roms/absent.nes): place a dump of your own cartridge there (never committed)'
        )
      end
    end

    context 'when the ROM exists', test_rom: [Nestest::ROM_PATH] do
      context 'but an earlier ROM does not exist' do
        subject(:command_line) { described_class.new(arguments, output: StringIO.new) }

        let(:arguments) { ['--rom', test_rom_path(Nestest::ROM_PATH), '--before', 'roms/absent.nes'] }

        before { allow(FrameBenchmark::Workload).to receive(:from_files) }

        it 'raises MissingRom naming it and plays nothing', :aggregate_failures do
          expect { command_line.run }
            .to raise_error(FrameBenchmark::MissingRom, %r{\ALocal ROM absent \(roms/absent.nes\)})
          expect(FrameBenchmark::Workload).not_to have_received(:from_files)
        end
      end

      context 'but the input script does not exist' do
        subject(:command_line) { described_class.new(arguments, output: StringIO.new) }

        let(:arguments) { ['--rom', test_rom_path(Nestest::ROM_PATH), '--input', 'scripts/absent.yml'] }

        it 'lets Errno::ENOENT through' do
          expect { command_line.run }.to raise_error(Errno::ENOENT, %r{scripts/absent.yml})
        end
      end

      context 'and the input script exists' do
        let(:input_script) do
          Tempfile.create(['input', '.yml']).tap do |file|
            file.write("1: [start]\n")
            file.close
          end
        end

        after { File.delete(input_script.path) }

        context 'and no earlier ROM is given' do
          subject(:command_line) { described_class.new(arguments, output:) }

          let(:arguments) do
            [
              '--rom',
              test_rom_path(Nestest::ROM_PATH),
              '--input',
              input_script.path,
              '--warm-up-frames',
              '0',
              '--frames',
              '1',
              '--runs',
              '1'
            ]
          end
          let(:output) { StringIO.new }

          it 'prints one JSON line with the configuration, the speeds, the digests and the Ruby' do
            command_line.run
            expect(JSON.parse(output.string, symbolize_names: true)).to include(
              configuration: CpuBenchmark::Configuration.current,
              frames_per_second: be_positive,
              milliseconds_per_frame: be_positive,
              percent_of_real_time: be_positive,
              spread: 0.0,
              frame_digest: match(/\A\h{64}\z/),
              audio_digest: match(/\A\h{64}\z/),
              ruby: RUBY_DESCRIPTION
            )
          end
        end

        context 'and earlier ROMs are given' do
          subject(:command_line) { described_class.new(arguments, output:) }

          let(:first_rom) { File.expand_path('../../bench/frame.rb', __dir__) }
          let(:second_rom) { File.expand_path('../../bench/cpu.rb', __dir__) }
          let(:arguments) do
            [
              '--rom',
              test_rom_path(Nestest::ROM_PATH),
              '--input',
              input_script.path,
              '--before',
              first_rom,
              '--before',
              second_rom,
              '--before-frames',
              '3',
              '--warm-up-frames',
              '2',
              '--frames',
              '1',
              '--runs',
              '1'
            ]
          end
          let(:output) { StringIO.new }
          let(:first_workload) { instance_double(FrameBenchmark::Workload, run: nil) }
          let(:second_workload) { instance_double(FrameBenchmark::Workload, run: nil) }
          let(:measured_workload) do
            instance_double(
              FrameBenchmark::Workload,
              run: FrameBenchmark::Sample.new(frames: 1, seconds: 0.5),
              frame_digest: 'measured frame',
              audio_digest: 'measured audio'
            )
          end

          # The earlier files are never loaded as ROMs: only their existence is checked.
          before do
            allow(FrameBenchmark::Workload)
              .to receive(:from_files)
              .with(rom: first_rom, input: input_script.path)
              .and_return(first_workload)
            allow(FrameBenchmark::Workload)
              .to receive(:from_files)
              .with(rom: second_rom, input: input_script.path)
              .and_return(second_workload)
            allow(FrameBenchmark::Workload)
              .to receive(:from_files)
              .with(rom: test_rom_path(Nestest::ROM_PATH), input: input_script.path)
              .and_return(measured_workload)
          end

          it 'plays each of them in order, then the measured ROM', :aggregate_failures do
            command_line.run
            expect(first_workload).to have_received(:run).with(frames: 3).once.ordered
            expect(second_workload).to have_received(:run).with(frames: 3).once.ordered
            expect(measured_workload).to have_received(:run).with(frames: 2).once.ordered
            expect(measured_workload).to have_received(:run).with(frames: 1).once.ordered
          end

          it "prints the measured ROM's speed and digests only" do
            command_line.run
            expect(JSON.parse(output.string, symbolize_names: true))
              .to include(frames_per_second: 2.0, frame_digest: 'measured frame', audio_digest: 'measured audio')
          end
        end
      end
    end
  end
end
