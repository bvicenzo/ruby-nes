# frozen_string_literal: true

require 'ruby/nes/frontends/settings'

# The controls the controls screen edits (plan 40), each device's (`:keys`, `:gamepad`) actions to the names of their
# inputs, from a Frontends::Config. An input assigned to an action replaces the action's inputs (decision 2) and leaves
# the action that held it, as the config file's rule does; restoring an action's defaults takes them back from the
# actions holding them, except from the menu action, which the screen never changes (decision 7). Its config is the
# file's to write, with the gamepad mappings and the ROMs folder it started from.
RSpec.describe Ruby::Nes::Frontends::Settings::Bindings do
  describe '#assign' do
    subject(:bindings) { described_class.new(Ruby::Nes::Frontends::Config.parse('')) }

    let(:defaults) { Ruby::Nes::Frontends::Config::DEFAULTS }
    let(:gamepad_defaults) { Ruby::Nes::Frontends::Config::GAMEPAD_DEFAULTS }

    context 'when the input is held by no action' do
      it 'binds it alone to the action, from no other action, the other device untouched', :aggregate_failures do
        taken_from = bindings.assign(:keys, :quit, 'q')

        expect(taken_from).to be_nil
        expect(bindings.inputs(:keys)).to eq(defaults.merge(quit: ['q']))
        expect(bindings.inputs(:gamepad)).to eq(gamepad_defaults)
      end
    end

    context 'when the action already holds it' do
      it 'leaves it alone on the action, from no other action', :aggregate_failures do
        taken_from = bindings.assign(:gamepad, :a, 'right_face_up')

        expect(taken_from).to be_nil
        expect(bindings.inputs(:gamepad)).to eq(gamepad_defaults.merge(a: ['right_face_up']))
      end
    end

    context 'when another action holds it' do
      context 'and that action holds others too' do
        it 'moves it, that action keeping the others, and names that action', :aggregate_failures do
          taken_from = bindings.assign(:gamepad, :save_state, 'right_face_left')

          expect(taken_from).to eq(:b)
          expect(bindings.inputs(:gamepad))
            .to eq(gamepad_defaults.merge(b: ['right_face_down'], save_state: ['right_face_left']))
        end
      end

      context "and it is that action's only input" do
        it 'moves it, leaving that action without one, and names that action', :aggregate_failures do
          taken_from = bindings.assign(:keys, :a, 'z')

          expect(taken_from).to eq(:b)
          expect(bindings.inputs(:keys)).to eq(defaults.merge(a: ['z'], b: []))
        end
      end
    end
  end

  describe '#restore' do
    subject(:bindings) { described_class.new(Ruby::Nes::Frontends::Config.parse(text)) }

    let(:defaults) { Ruby::Nes::Frontends::Config::DEFAULTS }

    context 'when the action has no default input' do
      let(:text) { "keys:\n  quit: q\n" }

      it 'leaves it without one' do
        bindings.restore(:keys, :quit)

        expect(bindings.inputs(:keys)).to eq(defaults)
      end
    end

    context 'when the action has defaults' do
      context 'and no other action holds them' do
        let(:text) { "keys:\n  pause: space\n" }

        it 'binds it to them' do
          bindings.restore(:keys, :pause)

          expect(bindings.inputs(:keys)).to eq(defaults)
        end
      end

      context 'but the menu action holds one of them' do
        let(:text) { "keys:\n  menu: p\n  pause: space\n" }

        it 'leaves it to the menu, the way out' do
          bindings.restore(:keys, :pause)

          expect(bindings.inputs(:keys)).to include(menu: ['p'], pause: [])
        end
      end

      context 'but another action holds one of them' do
        let(:text) { "gamepad:\n  a: right_face_right\n  b: right_face_up\n" }
        let(:gamepad_defaults) { Ruby::Nes::Frontends::Config::GAMEPAD_DEFAULTS }

        it 'takes it back, that action keeping the rest' do
          bindings.restore(:gamepad, :a)

          expect(bindings.inputs(:gamepad)).to eq(gamepad_defaults.merge(b: []))
        end
      end
    end
  end

  describe '#restore_all' do
    subject(:bindings) { described_class.new(Ruby::Nes::Frontends::Config.parse(text)) }

    let(:text) { "keys:\n  a: z\n  quit: q\ngamepad:\n  pause: middle\n" }

    it "binds every action of the device to its defaults, the other device's as they were", :aggregate_failures do
      bindings.restore_all(:keys)

      expect(bindings.inputs(:keys)).to eq(Ruby::Nes::Frontends::Config::DEFAULTS)
      expect(bindings.inputs(:gamepad)).to include(pause: ['middle'])
    end
  end

  describe '#config' do
    subject(:bindings) { described_class.new(config) }

    let(:config) do
      Ruby::Nes::Frontends::Config.parse("keys:\n  pause: space\nroms_directory: ~/nes\naudio:\n  volume: 40\n")
    end

    context 'when an input was assigned' do
      before { bindings.assign(:gamepad, :reset, 'middle') }

      it "holds the new bindings, with the config's other settings", :aggregate_failures do
        expect(bindings.config.keys).to include(pause: ['space'])
        expect(bindings.config.gamepad_buttons).to include(reset: ['middle'])
        expect(bindings.config).to have_attributes(
          gamepad_mappings: nil,
          roms_directory: '~/nes',
          volume: Ruby::Nes::Frontends::Volume.new(level: 4),
          viewport: Ruby::Nes::Frontends::Viewport::DEFAULT
        )
      end

      it 'leaves the config it started from as it was' do
        expect(config.gamepad_buttons).to include(reset: [])
      end
    end
  end
end
