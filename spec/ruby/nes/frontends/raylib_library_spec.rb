# frozen_string_literal: true

require 'ruby/nes/frontends/raylib_library'
require 'tmpdir'

# The raylib library each platform build of the raylib-bindings gem ships in its lib/ directory (plan 17): named by
# processor on macOS and Linux (libraylib.x86_64.dylib, libraylib.aarch64.so), and libraylib.dll on Windows.
RSpec.describe Ruby::Nes::Frontends::RaylibLibrary do
  describe '.path' do
    context 'when the system is macOS' do
      it "is the gem's library for the processor, as a dylib" do
        expect(described_class.path(gem_directory: '/gems/raylib', host_os: 'darwin24', host_cpu: 'arm64'))
          .to eq('/gems/raylib/lib/libraylib.arm64.dylib')
      end
    end

    context 'when the system is Linux' do
      it "is the gem's library for the processor, as a shared object" do
        expect(described_class.path(gem_directory: '/gems/raylib', host_os: 'linux-gnu', host_cpu: 'x86_64'))
          .to eq('/gems/raylib/lib/libraylib.x86_64.so')
      end
    end

    context 'when the system is Windows' do
      it "is the gem's libraylib.dll, whatever the processor" do
        expect(described_class.path(gem_directory: 'C:/gems/raylib', host_os: 'mingw32', host_cpu: 'x64'))
          .to eq('C:/gems/raylib/lib/libraylib.dll')
      end
    end

    context 'when the system is another one' do
      it 'raises LoadError naming it' do
        expect { described_class.path(gem_directory: '/gems/raylib', host_os: 'freebsd14', host_cpu: 'amd64') }
          .to raise_error(LoadError, /freebsd14/)
      end
    end
  end

  # The bindings stand in for the gem's ::Raylib, whose load_lib defines a function per raylib function once the library
  # opens, and only warns when it does not (FakeRaylibBindings; plan 49, decision 7).
  describe '.attach' do
    let(:directory) { Dir.mktmpdir }

    after { FileUtils.remove_entry(directory) }

    context 'when no file exists at the path' do
      let(:missing_path) { File.join(directory, 'libraylib.x86_64.so') }
      let(:bindings) { FakeRaylibBindings.new(opening: missing_path) }

      it 'raises LoadError naming the path' do
        expect { described_class.attach(missing_path, bindings:) }
          .to raise_error(LoadError, /missing: #{Regexp.escape(missing_path)}/)
      end

      it 'asks the bindings to load nothing', :aggregate_failures do
        expect { described_class.attach(missing_path, bindings:) }.to raise_error(LoadError)
        expect(bindings.loaded_paths).to be_empty
      end
    end

    context 'when the file exists' do
      let(:library_path) { File.join(directory, 'libraylib.x86_64.so') }

      before { File.write(library_path, '') }

      context 'but the bindings cannot open it' do
        let(:bindings) { FakeRaylibBindings.new }

        it 'raises OpenError naming the path and what may be missing' do
          expect { described_class.attach(library_path, bindings:) }
            .to raise_error(described_class::OpenError, /#{Regexp.escape(library_path)}.*library it links against/)
        end
      end

      context 'and the bindings attach it' do
        let(:bindings) { FakeRaylibBindings.new(opening: library_path) }

        it 'returns without error' do
          expect { described_class.attach(library_path, bindings:) }.not_to raise_error
        end
      end
    end
  end
end
