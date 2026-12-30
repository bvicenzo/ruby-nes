# frozen_string_literal: true

require 'fileutils'
require 'tmpdir'

require_relative '../../bench/spinel_benchmark'

RSpec.describe SpinelBenchmark::Release do
  describe '.new' do
    context 'when no name is informed' do
      it 'refuses it' do
        expect { described_class.new(name: nil) }
          .to raise_error(SpinelBenchmark::InvalidRelease, 'nil is not a Spinel release (such as 2026.12.22.1)')
      end
    end

    context 'when a name is informed' do
      context 'but it is not a dated tag' do
        it 'refuses it, naming it' do
          expect { described_class.new(name: 'master') }
            .to raise_error(SpinelBenchmark::InvalidRelease, '"master" is not a Spinel release (such as 2026.12.22.1)')
        end
      end

      context 'but a path follows the dated tag' do
        it 'refuses it, naming it' do
          expect { described_class.new(name: '2026.12.22/..') }
            .to raise_error(SpinelBenchmark::InvalidRelease, %r{"2026\.12\.22/\.\."})
        end
      end

      context 'and it is the tag of a day' do
        it 'keeps it' do
          expect(described_class.new(name: '2026.12.22').name).to eq('2026.12.22')
        end
      end

      context 'and it is the tag of a later release of the same day' do
        it 'keeps it' do
          expect(described_class.new(name: '2026.12.22.1').name).to eq('2026.12.22.1')
        end
      end
    end
  end

  describe '#archive_url' do
    subject(:release) { described_class.new(name: '2026.12.22.1') }

    it "is the archive's address among the release's downloads" do
      expect(release.archive_url)
        .to eq('https://github.com/matz/spinel/releases/download/2026.12.22.1/spinel-2026.12.22.1.tar.xz')
    end
  end

  describe '#directory' do
    subject(:release) { described_class.new(name: '2026.12.22.1', root: '/spinel') }

    it 'is a directory of its own under the root' do
      expect(release.directory).to eq('/spinel/2026.12.22.1')
    end
  end

  describe '#compiler' do
    subject(:release) { described_class.new(name: '2026.12.22.1', root: '/spinel') }

    it "is the executable of the release's directory" do
      expect(release.compiler).to eq('/spinel/2026.12.22.1/bin/spinel')
    end
  end

  describe '#built?' do
    subject(:release) { described_class.new(name: '2026.12.22.1', root:) }

    let(:root) { Dir.mktmpdir }

    after { FileUtils.remove_entry(root) }

    context 'when it was never downloaded' do
      it 'is not built' do
        expect(release).not_to be_built
      end
    end

    context 'when it was downloaded' do
      # The build writes the compiler before the libraries a compiled program needs, so the compiler proves nothing.
      before do
        FileUtils.mkdir_p(File.dirname(release.compiler))
        FileUtils.touch(release.compiler)
        File.chmod(0o755, release.compiler)
      end

      context 'but its build did not finish' do
        it 'is not built' do
          expect(release).not_to be_built
        end
      end

      context 'and its build finished' do
        before { release.finish_build }

        it 'is built' do
          expect(release).to be_built
        end
      end
    end
  end

  describe '.built' do
    let(:root) { Dir.mktmpdir }

    after { FileUtils.rm_rf(root) }

    context 'when the root does not exist' do
      before { Dir.rmdir(root) }

      it 'is empty' do
        expect(described_class.built(root:)).to eq([])
      end
    end

    context 'when the root exists' do
      context 'but it holds a build of its own, not releases' do
        before { FileUtils.mkdir_p([File.join(root, 'bin'), File.join(root, 'lib'), File.join(root, 'src')]) }

        it 'is empty' do
          expect(described_class.built(root:)).to eq([])
        end
      end

      context 'but the build of one release did not finish' do
        let(:unfinished) { described_class.new(name: '2026.12.22', root:) }
        let(:finished) { described_class.new(name: '2026.10.25', root:) }

        before do
          FileUtils.mkdir_p([unfinished.directory, finished.directory])
          finished.finish_build
        end

        it 'leaves that release out' do
          expect(described_class.built(root:)).to eq([finished])
        end
      end

      context 'and it holds several built releases' do
        let(:oldest) { described_class.new(name: '2026.12.22', root:) }
        let(:second_of_the_day) { described_class.new(name: '2026.12.22.2', root:) }
        let(:tenth_of_the_day) { described_class.new(name: '2026.12.22.10', root:) }

        before do
          FileUtils.mkdir_p([tenth_of_the_day.directory, second_of_the_day.directory, oldest.directory])
          [tenth_of_the_day, second_of_the_day, oldest].each(&:finish_build)
        end

        it 'lists them from the oldest to the newest' do
          expect(described_class.built(root:)).to eq([oldest, second_of_the_day, tenth_of_the_day])
        end
      end
    end
  end
end
