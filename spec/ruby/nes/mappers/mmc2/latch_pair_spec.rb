# frozen_string_literal: true

RSpec.describe Ruby::Nes::Mappers::Mmc2::LatchPair do
  describe '#watch' do
    subject(:latch_pair) { described_class.new(lower: lower_latch, upper: upper_latch) }

    let(:lower_latch) { instance_double(Ruby::Nes::Mappers::ChrLatch, watch: nil) }
    let(:upper_latch) { instance_double(Ruby::Nes::Mappers::ChrLatch, watch: nil) }

    context 'when the address is in the lower half of the pattern tables' do
      before { latch_pair.watch(0x0FFF) }

      it 'tells the lower latch only', :aggregate_failures do
        expect(lower_latch).to have_received(:watch).with(0x0FFF)
        expect(upper_latch).not_to have_received(:watch)
      end
    end

    context 'when the address is in the upper half of the pattern tables' do
      before { latch_pair.watch(0x1000) }

      it 'tells the upper latch only', :aggregate_failures do
        expect(upper_latch).to have_received(:watch).with(0x1000)
        expect(lower_latch).not_to have_received(:watch)
      end
    end
  end

  describe '#select_bank' do
    subject(:latch_pair) { described_class.new(lower: lower_latch, upper: upper_latch) }

    let(:lower_latch) { instance_double(Ruby::Nes::Mappers::ChrLatch, select_bank: nil) }
    let(:upper_latch) { instance_double(Ruby::Nes::Mappers::ChrLatch, select_bank: nil) }

    context 'when the latch is the lower one' do
      before { latch_pair.select_bank(described_class::LOWER, Ruby::Nes::Mappers::ChrLatch::ON_FE, 3) }

      it 'loads it only', :aggregate_failures do
        expect(lower_latch).to have_received(:select_bank).with(Ruby::Nes::Mappers::ChrLatch::ON_FE, 3)
        expect(upper_latch).not_to have_received(:select_bank)
      end
    end

    context 'when the latch is the upper one' do
      before { latch_pair.select_bank(described_class::UPPER, Ruby::Nes::Mappers::ChrLatch::ON_FD, 5) }

      it 'loads it only', :aggregate_failures do
        expect(upper_latch).to have_received(:select_bank).with(Ruby::Nes::Mappers::ChrLatch::ON_FD, 5)
        expect(lower_latch).not_to have_received(:select_bank)
      end
    end
  end
end
