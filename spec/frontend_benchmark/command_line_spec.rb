# frozen_string_literal: true

require_relative '../../bench/frontend_benchmark'

require 'json'
require 'stringio'

# bench/frontends.rb (plan 17, decision 2): runs a ROM in a windowed backend through the probe and prints what it
# measured as one JSON line, for `rake bench:frontends` to collect. The backend needs the optional `frontends` group;
# here it runs nestest for 3 frames in a hidden window.
RSpec.describe FrontendBenchmark::CommandLine do
  describe '#run' do
    context 'when the arguments are invalid' do
      subject(:command_line) { described_class.new(%w[game.nes --backend gosu], output: StringIO.new) }

      it 'raises the parse error' do
        expect { command_line.run }.to raise_error(OptionParser::InvalidArgument)
      end
    end

    context(
      'when the raylib backend runs a ROM',
      frontend_library: 'ruby/nes/frontends/raylib',
      test_rom: [Nestest::ROM_PATH]
    ) do
      subject(:command_line) { described_class.new(arguments, output:) }

      let(:output) { StringIO.new }

      context 'and no filter is asked for' do
        let(:arguments) { [test_rom_path(Nestest::ROM_PATH), '--backend', 'raylib', '--frames', '3', '--hidden'] }

        it 'prints the measurement as one JSON line, unfiltered' do
          command_line.run

          expect(JSON.parse(output.string, symbolize_names: true)).to include(
            backend: 'raylib',
            filter: 'none',
            frames: 3,
            present_milliseconds: a_kind_of(Float),
            frame_milliseconds: a_kind_of(Float),
            frames_per_second: a_kind_of(Float)
          )
        end
      end

      context 'and a filter is asked for' do
        let(:arguments) do
          [test_rom_path(Nestest::ROM_PATH), '--backend', 'raylib', '--frames', '3', '--hidden', '--filter', 'crt']
        end

        before { allow(Ruby::Nes::Frontends::Raylib).to receive(:new).and_call_original }

        it 'opens the window drawing through it, and says so', :aggregate_failures do
          command_line.run

          expect(Ruby::Nes::Frontends::Raylib).to have_received(:new)
            .with(hash_including(viewport: having_attributes(filter: Ruby::Nes::Frontends::Filter::CRT)))
          expect(JSON.parse(output.string, symbolize_names: true)).to include(filter: 'crt', frames: 3)
        end
      end
    end
  end
end
