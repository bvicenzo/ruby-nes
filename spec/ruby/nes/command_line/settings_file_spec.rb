# frozen_string_literal: true

require 'fileutils'
require 'tmpdir'
require 'ruby/nes/command_line'

# The window's config and the file it came from (plan 41, out of plan 40's controls screen): the controls screen and the
# settings screen start from its config and save theirs as they are left, written only when its text changed since it
# was last written, the window saying so, or why it could not be (and the error output too), to be tried again on the
# next save; as the window closes, the volume it plays at is written when it changed (decision 6), a failure said on
# the error output alone.
RSpec.describe Ruby::Nes::CommandLine::SettingsFile do
  describe '#config' do
    subject(:settings_file) do
      described_class.new(config:, config_path: nil, default_config_path: '/nowhere.yml', error_output: StringIO.new)
    end

    let(:config) { Ruby::Nes::Frontends::Config.parse("keys:\n  quit: q\n") }

    context 'when nothing was saved' do
      it 'is the config given' do
        expect(settings_file.config).to eq(config)
      end
    end
  end

  describe '#save' do
    subject(:settings_file) { described_class.new(config:, config_path:, default_config_path:, error_output:) }

    let(:directory) { Dir.mktmpdir }
    let(:config_path) { File.join(directory, 'config.yml') }
    let(:default_config_path) { File.join(directory, 'default.yml') }
    let(:error_output) { StringIO.new }
    let(:config) { Ruby::Nes::Frontends::Config.parse('') }
    let(:frontend) { instance_double(Ruby::Nes::Frontends::Base, notify: nil) }

    after { FileUtils.remove_entry(directory) }

    context 'when the text is the one last written' do
      let(:same_config) { Ruby::Nes::Frontends::Config.parse('') }

      it 'writes nothing and says nothing, the config held', :aggregate_failures do
        settings_file.save(same_config, frontend, 'Controls saved')

        expect(File).not_to exist(config_path)
        expect(frontend).not_to have_received(:notify)
        expect(settings_file.config).to equal(same_config)
      end
    end

    context 'when the text differs' do
      let(:changed_config) { Ruby::Nes::Frontends::Config.parse("keys:\n  quit: q\n") }

      context 'but the file cannot be written' do
        before { FileUtils.chmod(0o500, directory) }

        after { FileUtils.chmod(0o700, directory) }

        it 'says why in the window and on the error output, the config held', :aggregate_failures do
          settings_file.save(changed_config, frontend, 'Controls saved')

          expect(frontend).to have_received(:notify).with(/Permission denied/)
          expect(error_output.string).to match(/\Aruby-nes: Permission denied/)
          expect(settings_file.config).to equal(changed_config)
        end

        it 'writes it on the next save, once the file can be written' do
          settings_file.save(changed_config, frontend, 'Controls saved')
          FileUtils.chmod(0o700, directory)
          settings_file.save(changed_config, frontend, 'Controls saved')

          expect(File.read(config_path)).to eq(changed_config.text)
        end
      end

      context 'and the file is written' do
        it 'holds it, the window saying so once', :aggregate_failures do
          2.times { settings_file.save(changed_config, frontend, 'Settings saved') }

          expect(File.read(config_path)).to eq(changed_config.text)
          expect(frontend).to have_received(:notify).with('Settings saved').once
        end
      end
    end
  end

  describe '#close' do
    subject(:settings_file) { described_class.new(config:, config_path:, default_config_path:, error_output:) }

    let(:directory) { Dir.mktmpdir }
    let(:config_path) { File.join(directory, 'config.yml') }
    let(:default_config_path) { File.join(directory, 'default.yml') }
    let(:error_output) { StringIO.new }
    let(:config) { Ruby::Nes::Frontends::Config.parse("audio:\n  volume: 70\n") }

    after { FileUtils.remove_entry(directory) }

    context "when the window's volume and fullscreen are the config's" do
      let(:frontend) do
        instance_double(
          Ruby::Nes::Frontends::Base, volume: Ruby::Nes::Frontends::Volume.new(level: 7), fullscreen?: false
        )
      end

      it 'writes nothing' do
        settings_file.close(frontend)

        expect(File).not_to exist(config_path)
      end
    end

    context "when the window's volume differs" do
      let(:frontend) do
        instance_double(
          Ruby::Nes::Frontends::Base,
          volume: Ruby::Nes::Frontends::Volume.new(level: 3),
          fullscreen?: false,
          notify: nil
        )
      end

      context 'but the file cannot be written' do
        before { FileUtils.chmod(0o500, directory) }

        after { FileUtils.chmod(0o700, directory) }

        it 'says why on the error output alone', :aggregate_failures do
          settings_file.close(frontend)

          expect(error_output.string).to match(/\Aruby-nes: Permission denied/)
          expect(frontend).not_to have_received(:notify)
        end
      end

      context 'and the file is written' do
        it 'holds the volume' do
          settings_file.close(frontend)

          expect(Ruby::Nes::Frontends::Config.parse(File.read(config_path)).volume)
            .to eq(Ruby::Nes::Frontends::Volume.new(level: 3))
        end
      end
    end

    # Plan 43, decision 11: the fullscreen hotkey's toggle is kept as the volume is.
    context "when the window's fullscreen differs" do
      let(:frontend) do
        instance_double(
          Ruby::Nes::Frontends::Base, volume: Ruby::Nes::Frontends::Volume.new(level: 7), fullscreen?: true
        )
      end

      it 'writes it to the file' do
        settings_file.close(frontend)

        expect(Ruby::Nes::Frontends::Config.parse(File.read(config_path)).fullscreen).to be(true)
      end
    end
  end
end
