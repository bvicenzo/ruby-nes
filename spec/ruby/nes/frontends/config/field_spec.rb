# frozen_string_literal: true

require 'ruby/nes/frontends/config'

# A setting of a config file section (plan 41): its default, the words that say what it takes, and what it accepts. A
# boolean one, shared by `video:`'s crop_overscan, keep_awake and fullscreen (plan 43), takes true or false only.
RSpec.describe Ruby::Nes::Frontends::Config::Field do
  describe '.boolean' do
    describe '#default' do
      it 'is the one given' do
        expect(described_class.boolean(default: true).default).to be(true)
      end
    end

    describe '#takes' do
      it 'says true or false' do
        expect(described_class.boolean(default: true).takes).to eq('true or false')
      end
    end

    describe '#accepts' do
      context 'when the value is true' do
        it 'is accepted' do
          expect(described_class.boolean(default: true).accepts.call(true)).to be(true)
        end
      end

      context 'when the value is false' do
        it 'is accepted' do
          expect(described_class.boolean(default: true).accepts.call(false)).to be(true)
        end
      end

      context 'when the value is not true or false' do
        it 'is refused' do
          expect(described_class.boolean(default: true).accepts.call('true')).to be(false)
        end
      end

      # YAML gives nil for a setting written with no value (`fullscreen:`).
      context 'when the value is nil' do
        it 'is refused' do
          expect(described_class.boolean(default: true).accepts.call(nil)).to be(false)
        end
      end
    end
  end
end
