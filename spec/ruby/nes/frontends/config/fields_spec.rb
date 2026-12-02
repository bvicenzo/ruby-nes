# frozen_string_literal: true

require 'ruby/nes/frontends/config'

# A section of the window's config file that maps named settings to values (plan 41): `audio:` and `video:`. Each
# setting has a default, the words that say what it takes, and what it accepts; the section's settings here are a small
# made-up set. Reading it gives every setting, the file's value or the default; anything else is an error naming what
# is wrong. Its changes are the inverse, for writing the file back: the settings that differ from their defaults.
RSpec.describe Ruby::Nes::Frontends::Config::Fields do
  describe '#read' do
    subject(:section) { described_class.new(name: 'sound', fields:) }

    let(:fields) do
      {
        'level' => Ruby::Nes::Frontends::Config::Field.new(
          default: 5, takes: 'a whole number', accepts: ->(value) { value.is_a?(Integer) }
        ),
        'echo' => Ruby::Nes::Frontends::Config::Field.new(
          default: false, takes: 'true or false', accepts: ->(value) { [true, false].include?(value) }
        )
      }
    end

    context 'when the section is absent' do
      it "is every setting's default" do
        expect(section.read(nil)).to eq({ 'level' => 5, 'echo' => false })
      end
    end

    context 'when the section is false' do
      it 'raises InvalidConfig naming the section and its settings' do
        expect { section.read(false) }
          .to raise_error(Ruby::Nes::Frontends::Config::InvalidConfig, 'sound: maps level, echo to their values')
      end
    end

    context 'when the section is not a mapping' do
      it 'raises InvalidConfig naming the section and its settings' do
        expect { section.read([3]) }
          .to raise_error(Ruby::Nes::Frontends::Config::InvalidConfig, 'sound: maps level, echo to their values')
      end
    end

    context 'when the section is a mapping' do
      context 'but it names a setting the section does not take' do
        it 'raises InvalidConfig naming it and the settings taken' do
          expect { section.read({ 'level' => 3, 'pitch' => 2 }) }.to raise_error(
            Ruby::Nes::Frontends::Config::InvalidConfig, 'sound: not settings: pitch (it takes level, echo)'
          )
        end
      end

      context 'and it names only its settings' do
        context 'but a value is one its setting does not accept' do
          it 'raises InvalidConfig naming the setting, what it takes and the value' do
            expect { section.read({ 'level' => '3' }) }.to raise_error(
              Ruby::Nes::Frontends::Config::InvalidConfig, 'sound: level takes a whole number, not "3"'
            )
          end
        end

        context 'and every value is accepted' do
          context 'and it gives no setting' do
            it "is every setting's default" do
              expect(section.read({})).to eq({ 'level' => 5, 'echo' => false })
            end
          end

          context 'and it leaves a setting out' do
            it 'keeps its default, the others as given' do
              expect(section.read({ 'echo' => true })).to eq({ 'level' => 5, 'echo' => true })
            end
          end

          context 'and it gives every setting' do
            it 'is the values given' do
              expect(section.read({ 'echo' => true, 'level' => 8 })).to eq({ 'level' => 8, 'echo' => true })
            end
          end
        end
      end
    end
  end

  describe '#changes' do
    subject(:section) { described_class.new(name: 'sound', fields:) }

    let(:fields) do
      {
        'level' => Ruby::Nes::Frontends::Config::Field.new(
          default: 5, takes: 'a whole number', accepts: ->(value) { value.is_a?(Integer) }
        ),
        'echo' => Ruby::Nes::Frontends::Config::Field.new(
          default: false, takes: 'true or false', accepts: ->(value) { [true, false].include?(value) }
        )
      }
    end

    context 'when every value is its default' do
      it 'is empty' do
        expect(section.changes({ 'level' => 5, 'echo' => false })).to eq({})
      end
    end

    context 'when one value differs from its default' do
      it 'is that value alone, under its name' do
        expect(section.changes({ 'level' => 5, 'echo' => true })).to eq({ 'echo' => true })
      end
    end

    context 'when several values differ' do
      it "is them in the fields' order" do
        expect(section.changes({ 'echo' => true, 'level' => 2 }).to_a).to eq([['level', 2], ['echo', true]])
      end
    end
  end
end
