# frozen_string_literal: true

require 'ruby/nes/frontends/filter'

# What the picture's shader does to it (plan 44): nothing, scanlines between the NES's lines, or a CRT look. Not the
# hardware: a filter imitates a TV's screen, and needs room for it, screen pixels per NES line (decision 6).
RSpec.describe Ruby::Nes::Frontends::Filter do
  describe 'NAMES' do
    context "when the name is 'none'" do
      it 'is NONE' do
        expect(described_class::NAMES.fetch('none')).to eq(described_class::NONE)
      end
    end

    context "when the name is 'scanlines'" do
      it 'is SCANLINES' do
        expect(described_class::NAMES.fetch('scanlines')).to eq(described_class::SCANLINES)
      end
    end

    context "when the name is 'crt'" do
      it 'is CRT' do
        expect(described_class::NAMES.fetch('crt')).to eq(described_class::CRT)
      end
    end
  end

  describe 'NONE' do
    it 'is shader mode 0, at any scale' do
      expect(described_class::NONE).to eq(described_class.new(shader_mode: 0, minimum_scale: 0))
    end
  end

  describe 'SCANLINES' do
    it 'is shader mode 1, from scale 2' do
      expect(described_class::SCANLINES).to eq(described_class.new(shader_mode: 1, minimum_scale: 2))
    end
  end

  describe 'CRT' do
    it 'is shader mode 2, from scale 3' do
      expect(described_class::CRT).to eq(described_class.new(shader_mode: 2, minimum_scale: 3))
    end
  end

  describe '#drawable_at?' do
    subject(:filter) { described_class::SCANLINES }

    context 'when the scale is below its minimum' do
      it 'cannot be drawn' do
        expect(filter).not_to be_drawable_at(Rational(19, 10))
      end
    end

    context 'when the scale is its minimum' do
      it 'can be drawn' do
        expect(filter).to be_drawable_at(2)
      end
    end

    context 'when the scale is above its minimum' do
      it 'can be drawn' do
        expect(filter).to be_drawable_at(Rational(9, 2))
      end
    end
  end
end
