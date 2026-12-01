# frozen_string_literal: true

require 'fileutils'
require 'tmpdir'
require 'ruby/nes/command_line'

# The text of the window's key config (plan 18, decision 7): the file `--config` names, which must exist, or the
# default file, ~/.config/ruby-nes/config.yml, which may not: then the text is empty and every key keeps its default.
# The controls screen writes it back (plan 40, decision 1) whole and atomically, its folder created when missing, through
# a link to a file elsewhere (a dotfiles folder); a file written by hand, one that does not start with
# KeyConfig::HEADER, is first kept as `<file>.bak`.
RSpec.describe Ruby::Nes::CommandLine::ConfigFile do
  describe '.text' do
    let(:directory) { Dir.mktmpdir }
    let(:default_path) { File.join(directory, 'default.yml') }

    after { FileUtils.remove_entry(directory) }

    context 'when a path is given' do
      let(:path) { File.join(directory, 'keys.yml') }

      context 'but no file is there' do
        before { File.write(default_path, "keys:\n  a: x\n") }

        it 'raises Errno::ENOENT' do
          expect { described_class.text(path, default_path:) }.to raise_error(Errno::ENOENT, /keys\.yml/)
        end
      end

      context 'and a file is there' do
        before do
          File.write(path, "keys:\n  pause: space\n")
          File.write(default_path, "keys:\n  a: x\n")
        end

        it 'is its text' do
          expect(described_class.text(path, default_path:)).to eq("keys:\n  pause: space\n")
        end
      end
    end

    context 'when no path is given' do
      context 'and the default file is absent' do
        it 'is empty' do
          expect(described_class.text(nil, default_path:)).to eq('')
        end
      end

      context 'and the default file is there' do
        before { File.write(default_path, "keys:\n  a: x\n") }

        it 'is its text' do
          expect(described_class.text(nil, default_path:)).to eq("keys:\n  a: x\n")
        end
      end
    end
  end

  describe '.write' do
    let(:directory) { Dir.mktmpdir }
    let(:header) { Ruby::Nes::Frontends::KeyConfig::HEADER }
    let(:text) { "#{header}keys:\n  quit: q\n" }

    after { FileUtils.remove_entry(directory) }

    context 'when no path is given' do
      let(:default_path) { File.join(directory, 'default.yml') }

      it 'writes the text to the default file' do
        described_class.write(text, nil, default_path:)

        expect(File.read(default_path)).to eq(text)
      end
    end

    context 'when a path is given' do
      let(:default_path) { File.join(directory, 'default.yml') }

      context 'and no file is there' do
        context 'but its folder is missing' do
          let(:path) { File.join(directory, 'ruby-nes', 'config.yml') }

          it 'creates the folder with the file' do
            described_class.write(text, path, default_path:)

            expect(File.read(path)).to eq(text)
          end
        end

        context 'and its folder exists' do
          let(:path) { File.join(directory, 'config.yml') }

          it 'writes the text, backing up nothing', :aggregate_failures do
            described_class.write(text, path, default_path:)

            expect(File.read(path)).to eq(text)
            expect(File).not_to exist("#{path}.bak")
          end
        end
      end

      context 'and a file is there' do
        let(:path) { File.join(directory, 'config.yml') }

        context 'and it is a link to a file elsewhere' do
          let(:linked_path) { File.join(directory, 'dotfiles', 'config.yml') }

          before do
            FileUtils.mkdir_p(File.dirname(linked_path))
            File.write(linked_path, "#{header}keys:\n  pause: space\n")
            File.symlink(linked_path, path)
          end

          it 'writes through the link, which stays one', :aggregate_failures do
            described_class.write(text, path, default_path:)

            expect(File.read(linked_path)).to eq(text)
            expect(File).to be_symlink(path)
          end
        end

        context 'and the program wrote it' do
          before do
            File.write(path, "#{header}keys:\n  pause: space\n")
            File.write("#{path}.bak", "# by hand\nkeys:\n  a: x\n")
          end

          it 'replaces it, keeping the backup as it was', :aggregate_failures do
            described_class.write(text, path, default_path:)

            expect(File.read(path)).to eq(text)
            expect(File.read("#{path}.bak")).to eq("# by hand\nkeys:\n  a: x\n")
          end
        end

        context 'and it was written by hand' do
          context 'and no backup is there' do
            before { File.write(path, "# my keys\nkeys:\n  a: x\n") }

            it 'keeps it as the backup and writes the text', :aggregate_failures do
              described_class.write(text, path, default_path:)

              expect(File.read("#{path}.bak")).to eq("# my keys\nkeys:\n  a: x\n")
              expect(File.read(path)).to eq(text)
            end
          end

          context 'and a backup is there' do
            before do
              File.write(path, "# my keys\nkeys:\n  a: x\n")
              File.write("#{path}.bak", "# older keys\nkeys:\n  b: c\n")
            end

            it 'keeps it as the backup in place of the older one' do
              described_class.write(text, path, default_path:)

              expect(File.read("#{path}.bak")).to eq("# my keys\nkeys:\n  a: x\n")
            end
          end
        end
      end
    end
  end
end
