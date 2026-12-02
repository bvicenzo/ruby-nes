# frozen_string_literal: true

require 'ruby/nes/frontends/settings'

# A row of the settings screen turned with left and right (plan 41): the value one place before or after in its list,
# stopping at the ends.
RSpec.describe Ruby::Nes::Frontends::Settings::Dial do
  describe '.turn' do
    context 'when turning left from the first value' do
      it 'stays on the first' do
        expect(described_class.turn(%w[square 8:7], 'square', -1)).to eq('square')
      end
    end

    context 'when turning left from another value' do
      it 'is the one before' do
        expect(described_class.turn([1, 2, 3], 2, -1)).to eq(1)
      end
    end

    context 'when turning right from the last value' do
      it 'stays on the last' do
        expect(described_class.turn([false, true], true, 1)).to be(true)
      end
    end

    context 'when turning right from another value' do
      it 'is the one after' do
        expect(described_class.turn([1, 2, 3], 2, 1)).to eq(3)
      end
    end
  end
end
