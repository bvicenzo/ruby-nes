# frozen_string_literal: true

require 'ruby/nes/command_line'

# The window CommandLine::Window opens by default (plan 18): raylib, loaded only when a window is asked for, since its
# gem is in the optional `frontends` Gemfile group (plan 17, decision 5).
RSpec.describe Ruby::Nes::CommandLine::RaylibWindow do
  describe '.call' do
    let(:keys) { Ruby::Nes::Frontends::Config::DEFAULTS }
    let(:viewport) { Ruby::Nes::Frontends::Viewport.new(scale: 1, pixel_aspect: 1, crop_overscan: true) }

    context 'when the window library cannot be loaded' do
      let(:library) { 'ruby/nes/frontends/absent_backend' }

      it 'raises an Error naming how to install it' do
        expect { described_class.call(keys:, viewport:, jit_name: 'yjit', library:) }
          .to raise_error(Ruby::Nes::Error, /absent_backend.*bundle config set --local with frontends/)
      end
    end

    context 'when the window library loads', frontend_library: 'ruby/nes/frontends/raylib' do
      # The gem's platform build without its raylib library file: reinstalling the gem is the fix.
      context 'but the window finds no raylib library file' do
        before do
          allow(Ruby::Nes::Frontends::Raylib).to receive(:new)
            .and_raise(LoadError, 'the raylib library is missing: /gems/raylib/lib/libraylib.x86_64.so')
        end

        it 'raises an Error naming how to install it' do
          expect { described_class.call(keys:, viewport:, jit_name: 'yjit', hidden: true) }
            .to raise_error(Ruby::Nes::Error, /libraylib\.x86_64\.so.*bundle config set --local with frontends/)
        end
      end

      # A library the raylib library links against missing from the system, as libOpenGL.so.0 on a bare Linux (plan
      # 49, decision 7): the group is installed, so the install hint would send the user to the wrong fix.
      context 'but the window cannot open the raylib library' do
        let(:open_error) do
          Ruby::Nes::Frontends::RaylibLibrary::OpenError.new(
            'the raylib library could not be opened: /gems/raylib/lib/libraylib.x86_64.so'
          )
        end

        before { allow(Ruby::Nes::Frontends::Raylib).to receive(:new).and_raise(open_error) }

        it 'raises an Error naming the library, with no install hint' do
          expect { described_class.call(keys:, viewport:, jit_name: 'yjit', hidden: true) }
            .to raise_error(Ruby::Nes::Error, open_error.message)
        end
      end

      # The window's palette shader may not compile or link on the graphics driver (plan 32, decision 2).
      context 'but the window rejects its palette shader' do
        before do
          allow(Ruby::Nes::Frontends::Raylib).to receive(:new)
            .and_raise(Ruby::Nes::Frontends::RaylibPicture::ShaderError, 'the palette shader did not compile or link')
        end

        it 'raises an Error naming the shader' do
          expect { described_class.call(keys:, viewport:, jit_name: 'yjit', hidden: true) }
            .to raise_error(Ruby::Nes::Error, 'the palette shader did not compile or link')
        end
      end

      context 'and the window opens' do
        it 'opens a raylib window' do
          frontend = described_class.call(keys:, viewport:, jit_name: 'yjit', hidden: true)
          expect(frontend).to be_a(Ruby::Nes::Frontends::Raylib)
        ensure
          frontend&.close
        end
      end
    end
  end
end
