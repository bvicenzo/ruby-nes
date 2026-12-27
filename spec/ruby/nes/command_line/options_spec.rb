# frozen_string_literal: true

require 'ruby/nes/command_line'

# The command line's arguments (plan 16, decision 7; plan 18): `ruby-nes ROM [--jit=none|yjit|zjit]`, then the window's
# `[--scale N] [--aspect square|8:7] [--[no-]crop-overscan] [--config PATH]` or the headless run's `--headless [--frames
# N] [--screenshot FRAME:PATH] [--input SCRIPT]`. The window takes a folder of ROMs instead, or no path at all, for the
# ROM browser (plan 37); the headless run needs a ROM. Frames count from 1 and numbers are decimal; 60 frames, one
# second of emulation, when --frames is not given; the default config with sound otherwise. The JIT is nil unless asked,
# so the run picks the default one this Ruby has (plan 53, decision 4). The window's scale, pixel aspect and crop are
# left to the config file unless given, and then win over it for the run (plan 41, decision 7). --help and --version ask
# only for information, so they need no ROM. A run makes audio (at Audio::SAMPLE_RATE, plan 24) when its frontend plays
# or keeps it: the window unless --no-audio, the headless run only with --wav.
RSpec.describe Ruby::Nes::CommandLine::Options do
  describe '.parse' do
    context 'when --help is given' do
      let(:arguments) { %w[--help] }

      it 'asks to print the usage and the options' do
        expect(described_class.parse(arguments).information)
          .to include('Usage: ruby-nes ROM', 'ruby-nes [FOLDER]', '--screenshot', 'none, yjit, zjit (zjit)')
      end
    end

    context 'when --version is given' do
      let(:arguments) { %w[--version] }

      it 'asks to print the version' do
        expect(described_class.parse(arguments).information).to eq("ruby-nes #{Ruby::Nes::VERSION}")
      end
    end

    context 'when neither --help nor --version is given' do
      context 'and no path is given' do
        context 'and the run is headless' do
          let(:arguments) { %w[--headless] }

          it 'raises a parse error naming the ROM' do
            expect { described_class.parse(arguments) }.to raise_error(OptionParser::ParseError, /ROM/)
          end
        end

        context 'and the run is in the window' do
          let(:arguments) { %w[--scale 2] }

          it 'holds no path, for the ROM browser' do
            expect(described_class.parse(arguments)).to have_attributes(path: nil, scale: 2)
          end
        end
      end

      context 'and a path is given' do
        context 'but more than one' do
          let(:arguments) { %w[game.nes other.nes] }

          it 'raises a parse error naming the extra one' do
            expect { described_class.parse(arguments) }.to raise_error(OptionParser::ParseError, /other\.nes/)
          end
        end

        context 'and only one' do
          context 'but --frames is below 1' do
            let(:arguments) { %w[game.nes --frames 0] }

            it 'raises a parse error' do
              expect { described_class.parse(arguments) }.to raise_error(OptionParser::ParseError, /--frames 0/)
            end
          end

          context 'but --jit is not none, yjit or zjit' do
            let(:arguments) { %w[game.nes --jit mjit] }

            it 'raises a parse error' do
              expect { described_class.parse(arguments) }.to raise_error(OptionParser::ParseError, /--jit mjit/)
            end
          end

          context 'but --scale is below 1' do
            let(:arguments) { %w[game.nes --scale 0] }

            it 'raises a parse error' do
              expect { described_class.parse(arguments) }.to raise_error(OptionParser::ParseError, /--scale 0/)
            end
          end

          context 'but --aspect is not square or 8:7' do
            let(:arguments) { %w[game.nes --aspect 4:3] }

            it 'raises a parse error' do
              expect { described_class.parse(arguments) }.to raise_error(OptionParser::ParseError, /--aspect 4:3/)
            end
          end

          context 'but a --screenshot is not FRAME:PATH' do
            let(:arguments) { %w[game.nes --screenshot out.png] }

            it 'raises a parse error' do
              expect { described_class.parse(arguments) }.to raise_error(OptionParser::ParseError, /out\.png/)
            end
          end

          context 'but a --screenshot frame is below 1' do
            let(:arguments) { %w[game.nes --screenshot 0:out.png] }

            it 'raises a parse error' do
              expect { described_class.parse(arguments) }.to raise_error(OptionParser::ParseError, /at least 1/)
            end
          end

          context 'but a --screenshot frame is past the last frame run' do
            let(:arguments) { %w[game.nes --frames 4 --screenshot 5:out.png] }

            it 'raises a parse error' do
              expect { described_class.parse(arguments) }.to raise_error(OptionParser::ParseError, /frame 5.*4 frames/)
            end
          end

          context 'but two --screenshot options name the same frame' do
            let(:arguments) { %w[game.nes --screenshot 2:a.png --screenshot 2:b.png] }

            it 'raises a parse error' do
              expect { described_class.parse(arguments) }.to raise_error(OptionParser::ParseError, /frame 2/)
            end
          end

          context 'and every option is valid' do
            context 'and no option is given' do
              let(:arguments) { %w[game.nes] }

              it 'holds the defaults' do
                expect(described_class.parse(arguments)).to have_attributes(
                  path: 'game.nes',
                  jit: nil,
                  headless: false,
                  scale: nil,
                  pixel_aspect: nil,
                  crop_overscan: nil,
                  config_path: nil,
                  frames: 60,
                  screenshots: {},
                  input_path: nil,
                  audio: true,
                  wav_path: nil,
                  information: nil
                )
              end
            end

            context 'and --no-crop-overscan is given' do
              let(:arguments) { %w[game.nes --no-crop-overscan] }

              it 'keeps the overscan shown' do
                expect(described_class.parse(arguments).crop_overscan).to be(false)
              end
            end

            context 'and every option is given' do
              let(:arguments) do
                %w[--headless game.nes --jit=zjit --scale 2 --aspect 8:7 --crop-overscan --config keys.yml --no-audio] +
                  %w[--frames 120 --screenshot 60:a.png --screenshot 120:b:c.png --input moves.yml --wav out.wav]
              end

              it 'holds each of them' do
                expect(described_class.parse(arguments)).to have_attributes(
                  path: 'game.nes',
                  jit: 'zjit',
                  headless: true,
                  scale: 2,
                  pixel_aspect: Rational(8, 7),
                  crop_overscan: true,
                  config_path: 'keys.yml',
                  frames: 120,
                  screenshots: { 60 => 'a.png', 120 => 'b:c.png' },
                  input_path: 'moves.yml',
                  audio: false,
                  wav_path: 'out.wav'
                )
              end
            end

            context 'and the numbers have leading zeros' do
              let(:arguments) { %w[game.nes --frames 010 --screenshot 08:a.png --scale 08] }

              it 'reads them as decimal' do
                expect(described_class.parse(arguments))
                  .to have_attributes(frames: 10, screenshots: { 8 => 'a.png' }, scale: 8)
              end
            end
          end
        end
      end
    end
  end

  describe '#audio_sample_rate' do
    subject(:options) { described_class.parse(arguments) }

    context 'when the run is headless' do
      context 'and no WAV file is asked' do
        let(:arguments) { %w[game.nes --headless] }

        it 'is nil' do
          expect(options.audio_sample_rate).to be_nil
        end
      end

      context 'and a WAV file is asked' do
        let(:arguments) { %w[game.nes --headless --wav out.wav] }

        it 'is the audio sample rate' do
          expect(options.audio_sample_rate).to eq(48_000)
        end
      end
    end

    context 'when the run is in the window' do
      context 'and --no-audio is given' do
        let(:arguments) { %w[game.nes --no-audio] }

        it 'is nil' do
          expect(options.audio_sample_rate).to be_nil
        end
      end

      context 'and --no-audio is not given' do
        let(:arguments) { %w[game.nes] }

        it 'is the audio sample rate' do
          expect(options.audio_sample_rate).to eq(48_000)
        end
      end
    end
  end

  describe '#viewport_over' do
    subject(:options) { described_class.parse(arguments) }

    context 'when no viewport option is given' do
      let(:arguments) { %w[game.nes] }
      let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 4, pixel_aspect: Rational(8, 7), crop_overscan: true) }

      it 'is the viewport given' do
        expect(options.viewport_over(viewport)).to eq(viewport)
      end
    end

    context 'when --scale is given' do
      let(:arguments) { %w[game.nes --scale 2] }
      let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 4, pixel_aspect: Rational(8, 7), crop_overscan: true) }

      it 'is the viewport at that scale' do
        expect(options.viewport_over(viewport))
          .to eq(Ruby::Nes::Frontends::Viewport.new(scale: 2, pixel_aspect: Rational(8, 7), crop_overscan: true))
      end
    end

    context 'when --aspect is given' do
      let(:arguments) { %w[game.nes --aspect square] }
      let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 4, pixel_aspect: Rational(8, 7), crop_overscan: true) }

      it 'is the viewport with that pixel aspect' do
        expect(options.viewport_over(viewport))
          .to eq(Ruby::Nes::Frontends::Viewport.new(scale: 4, pixel_aspect: 1, crop_overscan: true))
      end
    end

    context 'when --crop-overscan is given' do
      let(:arguments) { %w[game.nes --crop-overscan] }
      let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 4, pixel_aspect: 1, crop_overscan: false) }

      it 'is the viewport with the overscan cropped' do
        expect(options.viewport_over(viewport))
          .to eq(Ruby::Nes::Frontends::Viewport.new(scale: 4, pixel_aspect: 1, crop_overscan: true))
      end
    end

    context 'when --no-crop-overscan is given' do
      let(:arguments) { %w[game.nes --no-crop-overscan] }
      let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 4, pixel_aspect: 1, crop_overscan: true) }

      it 'is the viewport with the overscan shown' do
        expect(options.viewport_over(viewport))
          .to eq(Ruby::Nes::Frontends::Viewport.new(scale: 4, pixel_aspect: 1, crop_overscan: false))
      end
    end
  end
end
