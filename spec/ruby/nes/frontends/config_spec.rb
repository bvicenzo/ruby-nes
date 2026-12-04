# frozen_string_literal: true

require 'ruby/nes/frontends/config'

# The window's controls as the config file sets them (plan 18, decision 7; plan 36): a `keys:` section mapping each
# action, a controller button or a hotkey, to keyboard keys; a `gamepad:` section mapping the same actions to gamepad
# buttons, the hotkeys with none by default (plan 40, decision 3); and `gamepad_mappings:`, text in the SDL
# GameControllerDB format for pads raylib does not know (plan 36, decision 4); and `roms_directory:`, the folder the ROM
# browser lists when the command line names none (plan 37, decision 1). Each section's rules are Config::Bindings's;
# anything else in the file is an error that names what is wrong. Its text is the file as the program writes it back
# (plan 40, decision 1): a header, then only what differs from the defaults.
RSpec.describe Ruby::Nes::Frontends::Config do
  describe '.parse' do
    context 'when the text cannot be loaded as YAML' do
      let(:text) { "keys:\n  a: [x\n" }

      it 'raises InvalidConfig' do
        expect { described_class.parse(text) }.to raise_error(described_class::InvalidConfig, /YAML/)
      end
    end

    context 'when the text is empty' do
      it 'keeps every default, without gamepad mappings or a ROMs folder', :aggregate_failures do
        config = described_class.parse('')

        expect(config.keys).to eq(described_class::DEFAULTS)
        expect(config.gamepad_buttons).to eq(described_class::GAMEPAD_DEFAULTS)
        expect(config.gamepad_mappings).to be_nil
        expect(config.roms_directory).to be_nil
        expect(config.volume).to eq(Ruby::Nes::Frontends::Volume::FULL)
        expect(config.viewport).to eq(Ruby::Nes::Frontends::Viewport::DEFAULT)
        expect(config.keep_awake).to be(true)
        expect(config.fullscreen).to be(false)
      end
    end

    context 'when the text holds something other than a mapping' do
      let(:text) { "- a\n- x\n" }

      it 'raises InvalidConfig' do
        expect { described_class.parse(text) }.to raise_error(described_class::InvalidConfig, /keys, gamepad/)
      end
    end

    context 'when the text is a mapping' do
      context 'but it has a section it does not know' do
        let(:text) { "keys:\n  a: x\ncheats:\n  lives: 9\n" }

        it 'raises InvalidConfig naming it' do
          expect { described_class.parse(text) }.to raise_error(described_class::InvalidConfig, /cheats/)
        end
      end

      context 'and every section is known' do
        context 'but its audio section is invalid' do
          let(:text) { "audio:\n  volume: 75\n" }

          it 'raises InvalidConfig' do
            expect { described_class.parse(text) }.to raise_error(described_class::InvalidConfig, /audio: volume/)
          end
        end

        context 'but its video section is invalid' do
          let(:text) { "video:\n  scale: 0\n" }

          it 'raises InvalidConfig' do
            expect { described_class.parse(text) }.to raise_error(described_class::InvalidConfig, /video: scale/)
          end
        end

        context 'but its gamepad mappings are not text' do
          let(:text) { "gamepad_mappings:\n  - 0300\n" }

          it 'raises InvalidConfig' do
            expect { described_class.parse(text) }.to raise_error(described_class::InvalidConfig, /gamepad_mappings:/)
          end
        end

        context 'but its ROMs folder is not text' do
          let(:text) { "roms_directory: [roms]\n" }

          it 'raises InvalidConfig' do
            expect { described_class.parse(text) }.to raise_error(described_class::InvalidConfig, /roms_directory:/)
          end
        end

        context 'and its sections are valid' do
          context 'and it has a keys section' do
            let(:text) { "keys:\n  pause: space\n" }

            it 'binds the keys it names, keeping the other defaults' do
              expect(described_class.parse(text).keys).to eq(described_class::DEFAULTS.merge(pause: ['space']))
            end
          end

          # Escape quits at once, as before plan 38 (decision 2), by the file's rule.
          context 'and it gives escape to quit' do
            let(:text) { "keys:\n  quit: escape\n" }

            it 'leaves the menu without a key' do
              expect(described_class.parse(text).keys).to include(quit: ['escape'], menu: [])
            end
          end

          context 'and it has a gamepad section' do
            let(:text) { "gamepad:\n  a: right_trigger_1\n" }

            it 'binds the gamepad buttons it names, keeping the other defaults' do
              expect(described_class.parse(text).gamepad_buttons)
                .to eq(described_class::GAMEPAD_DEFAULTS.merge(a: ['right_trigger_1']))
            end
          end

          context 'and its gamepad section names a hotkey' do
            let(:text) { "gamepad:\n  save_state: left_trigger_1\n" }

            it 'binds its gamepad buttons, keeping the other defaults' do
              expect(described_class.parse(text).gamepad_buttons)
                .to eq(described_class::GAMEPAD_DEFAULTS.merge(save_state: ['left_trigger_1']))
            end
          end

          context 'and it has gamepad mappings' do
            let(:mappings) { "03000000790000001100000010010000,Pad,a:b2,b:b1,platform:Linux,\n" }
            let(:text) { "gamepad_mappings: #{mappings.inspect}\n" }

            it 'keeps their text' do
              expect(described_class.parse(text).gamepad_mappings).to eq(mappings)
            end
          end

          context 'and it has a ROMs folder' do
            let(:text) { "roms_directory: ~/games/nes\n" }

            it 'keeps its path as written' do
              expect(described_class.parse(text).roms_directory).to eq('~/games/nes')
            end
          end

          context 'and it has an audio section' do
            let(:text) { "audio:\n  volume: 40\n" }

            it 'keeps its volume' do
              expect(described_class.parse(text).volume).to eq(Ruby::Nes::Frontends::Volume.new(level: 4))
            end
          end

          context 'and it has a video section' do
            let(:text) { "video:\n  scale: 2\n  crop_overscan: true\n" }

            it 'keeps its viewport' do
              expect(described_class.parse(text).viewport)
                .to eq(Ruby::Nes::Frontends::Viewport.new(scale: 2, pixel_aspect: 1, crop_overscan: true))
            end
          end

          context 'and its video section lets the screen sleep' do
            let(:text) { "video:\n  keep_awake: false\n" }

            it 'keeps that' do
              expect(described_class.parse(text).keep_awake).to be(false)
            end
          end

          context 'and its video section opens fullscreen' do
            let(:text) { "video:\n  fullscreen: true\n" }

            it 'keeps that' do
              expect(described_class.parse(text).fullscreen).to be(true)
            end
          end
        end
      end
    end
  end

  describe '#unbound_actions' do
    context 'when every action has a key' do
      subject(:config) { described_class.parse("keys:\n  quit: q\n") }

      it 'is empty' do
        expect(config.unbound_actions).to be_empty
      end
    end

    context 'when actions are left without a key' do
      # Quit has no key by default (plan 38, decision 2): naming it would warn at every start.
      context 'and an action has no key by default' do
        subject(:config) { described_class.parse("keys:\n  pause: space\n") }

        it 'leaves it out' do
          expect(config.unbound_actions).to be_empty
        end
      end

      context 'and actions had a key by default' do
        subject(:config) { described_class.parse("keys:\n  a: z\n  quit: escape\n  reset: []\n") }

        it 'names them' do
          expect(config.unbound_actions).to contain_exactly(:b, :menu, :reset)
        end
      end
    end

    context 'when actions are left without a gamepad button only' do
      subject(:config) { described_class.parse("gamepad:\n  start: []\n") }

      it 'is empty' do
        expect(config.unbound_actions).to be_empty
      end
    end
  end

  describe '#text' do
    subject(:config) do
      described_class.new(
        keys:, gamepad_buttons:, gamepad_mappings:, roms_directory:, volume:, viewport:, keep_awake:, fullscreen:
      )
    end

    context 'when nothing differs from the defaults and no text section is given' do
      let(:keys) { described_class::DEFAULTS }
      let(:gamepad_buttons) { described_class::GAMEPAD_DEFAULTS }
      let(:gamepad_mappings) { nil }
      let(:roms_directory) { nil }
      let(:volume) { Ruby::Nes::Frontends::Volume::FULL }
      let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT }
      let(:keep_awake) { true }
      let(:fullscreen) { false }

      it 'is the header alone' do
        expect(config.text).to eq(described_class::HEADER)
      end
    end

    context 'when sections have something to write' do
      let(:gamepad_mappings) { nil }
      let(:roms_directory) { nil }
      let(:gamepad_buttons) { described_class::GAMEPAD_DEFAULTS }

      context 'but some have nothing' do
        let(:keys) { described_class::DEFAULTS.merge(pause: ['space']) }
        let(:volume) { Ruby::Nes::Frontends::Volume::FULL }
        let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT }
        let(:keep_awake) { true }
        let(:fullscreen) { false }

        it 'leaves them out' do
          expect(YAML.safe_load(config.text)).to eq({ 'keys' => { 'pause' => 'space' } })
        end
      end

      context 'and an action holds one input' do
        let(:keys) { described_class::DEFAULTS.merge(quit: ['q']) }
        let(:volume) { Ruby::Nes::Frontends::Volume::FULL }
        let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT }
        let(:keep_awake) { true }
        let(:fullscreen) { false }

        it 'writes its name' do
          expect(config.text).to end_with("keys:\n  quit: q\n")
        end
      end

      context 'and an action holds several inputs' do
        let(:keys) { described_class::DEFAULTS.merge(b: %w[z left_control]) }
        let(:volume) { Ruby::Nes::Frontends::Volume::FULL }
        let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT }
        let(:keep_awake) { true }
        let(:fullscreen) { false }

        it 'writes them as a list' do
          expect(YAML.safe_load(config.text).dig('keys', 'b')).to eq(%w[z left_control])
        end
      end

      context 'and an action holds none' do
        let(:keys) { described_class::DEFAULTS.merge(reset: []) }
        let(:volume) { Ruby::Nes::Frontends::Volume::FULL }
        let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT }
        let(:keep_awake) { true }
        let(:fullscreen) { false }

        it 'writes an empty list' do
          expect(YAML.safe_load(config.text).dig('keys', 'reset')).to eq([])
        end
      end

      context 'and the volume differs' do
        let(:keys) { described_class::DEFAULTS }
        let(:volume) { Ruby::Nes::Frontends::Volume.new(level: 4) }
        let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT }
        let(:keep_awake) { true }
        let(:fullscreen) { false }

        it 'writes an audio section' do
          expect(config.text).to end_with("audio:\n  volume: 40\n")
        end
      end

      context 'and the viewport differs' do
        let(:keys) { described_class::DEFAULTS }
        let(:volume) { Ruby::Nes::Frontends::Volume::FULL }
        let(:viewport) do
          Ruby::Nes::Frontends::Viewport.new(scale: 2, pixel_aspect: Rational(8, 7), crop_overscan: false)
        end
        let(:keep_awake) { true }
        let(:fullscreen) { false }

        it 'writes a video section' do
          expect(config.text).to end_with("video:\n  scale: 2\n  aspect: '8:7'\n")
        end
      end

      context 'and the screen is not kept awake' do
        let(:keys) { described_class::DEFAULTS }
        let(:volume) { Ruby::Nes::Frontends::Volume::FULL }
        let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT }
        let(:keep_awake) { false }
        let(:fullscreen) { false }

        it 'writes it in the video section' do
          expect(config.text).to end_with("video:\n  keep_awake: false\n")
        end
      end

      context 'and the window is fullscreen' do
        let(:keys) { described_class::DEFAULTS }
        let(:volume) { Ruby::Nes::Frontends::Volume::FULL }
        let(:viewport) { Ruby::Nes::Frontends::Viewport::DEFAULT }
        let(:keep_awake) { true }
        let(:fullscreen) { true }

        it 'writes it in the video section' do
          expect(config.text).to end_with("video:\n  fullscreen: true\n")
        end
      end
    end

    context 'when every section has something to write' do
      let(:keys) { described_class::DEFAULTS.merge(a: ['z'], b: []) }
      let(:gamepad_buttons) { described_class::GAMEPAD_DEFAULTS.merge(save_state: ['left_trigger_1']) }
      let(:gamepad_mappings) do
        "03000000790000001100000010010000,Pad,a:b2,b:b1,platform:Linux,\n" \
          "030000005e0400008e02000010010000,Other pad,a:b0,b:b1,platform:Linux,\n"
      end
      let(:roms_directory) { '~/games/nes' }
      let(:volume) { Ruby::Nes::Frontends::Volume.new(level: 3) }
      let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 5, pixel_aspect: Rational(8, 7), crop_overscan: true) }
      let(:keep_awake) { false }
      let(:fullscreen) { true }

      it 'starts with the header' do
        expect(config.text).to start_with(described_class::HEADER)
      end

      it 'is read back by .parse as the same config', :aggregate_failures do
        read_back = described_class.parse(config.text)

        expect(read_back.keys).to eq(keys)
        expect(read_back.gamepad_buttons).to eq(gamepad_buttons)
        expect(read_back.gamepad_mappings).to eq(gamepad_mappings)
        expect(read_back.roms_directory).to eq(roms_directory)
        expect(read_back.volume).to eq(volume)
        expect(read_back.viewport).to eq(viewport)
        expect(read_back.keep_awake).to be(keep_awake)
        expect(read_back.fullscreen).to be(fullscreen)
      end
    end
  end

  describe '#with' do
    context 'when the screen is not kept awake' do
      subject(:config) { described_class.parse("video:\n  keep_awake: false\n") }

      it 'keeps it so in the copy' do
        expect(config.with(volume: Ruby::Nes::Frontends::Volume.new(level: 4)).keep_awake).to be(false)
      end
    end

    context 'when the window is fullscreen' do
      subject(:config) { described_class.parse("video:\n  fullscreen: true\n") }

      it 'keeps it so in the copy' do
        expect(config.with(volume: Ruby::Nes::Frontends::Volume.new(level: 4)).fullscreen).to be(true)
      end
    end
  end
end
