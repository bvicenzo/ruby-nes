# frozen_string_literal: true

require_relative '../../bench/frame_benchmark'

RSpec.describe 'spinel/sig/nes.rbs', test_rom: [Nestest::ROM_PATH] do
  # Spinel trusts the seeds about the values it can't see, and one that names a variable the code renamed pins nothing:
  # the binary would only get slower (plan 54).
  describe 'its instance variables' do
    let(:seeds) { TypeSeeds.new(File.read(File.expand_path('../../spinel/sig/nes.rbs', __dir__))) }
    let(:console) { Ruby::Nes::Console.new(Ruby::Nes::Cartridge::Loader.from_file(test_rom_path(Nestest::ROM_PATH))) }

    context 'when a console has just powered up' do
      it 'hold what they are seeded with' do
        expect(seeds.mismatches(console)).to eq([])
      end
    end

    context 'when a console has played some frames' do
      before { 10.times { console.run_frame } }

      it 'hold what they are seeded with' do
        expect(seeds.mismatches(console)).to eq([])
      end
    end
  end
end
