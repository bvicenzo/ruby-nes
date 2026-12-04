# frozen_string_literal: true

module Ruby
  module Nes
    class CommandLine
      # The window's config and the file it came from (plan 41, out of CommandLine::Controls): what the controls screen
      # and the settings screen start from and write as they are left (plan 40, decision 6), and the volume the window
      # plays at and its fullscreen, written as it closes (plan 41, decision 6; plan 43, decision 11). A config is
      # written only when its text differs from the text last written (CommandLine::ConfigFile); one that could not be
      # is tried again on the next write, the screens starting from it either way. Off the hot path.
      class SettingsFile
        # The window's Frontends::Config as last saved.
        attr_reader :config

        # `config` is the window's Frontends::Config, read from the file at `config_path`, or from the default file when
        # it is nil; warnings go to `error_output`.
        def initialize(config:, config_path:, default_config_path:, error_output:)
          @config = config
          @written_text = config.text
          @config_path = config_path
          @default_config_path = default_config_path
          @error_output = error_output
        end

        # `config` becomes the window's, and is written when it changed, `frontend` (Frontends::Base) saying `saved`, or
        # why it could not be, which the error output says too.
        def save(config, frontend, saved)
          @config = config
          return unless changed?

          write
          frontend.notify(saved)
        rescue SystemCallError => error
          frontend.notify(error.message)
          warn(error)
        end

        # As the window closes: the volume `frontend` plays at and whether it is fullscreen (plan 43, decision 11)
        # become the config's, written when they changed; a failure is said on the error output alone.
        def close(frontend)
          @config = @config.with(volume: frontend.volume, fullscreen: frontend.fullscreen?)
          write if changed?
        rescue SystemCallError => error
          warn(error)
        end

        private

        # Whether the config's text differs from the text last written.
        def changed? = @config.text != @written_text

        def write
          text = @config.text
          ConfigFile.write(text, @config_path, default_path: @default_config_path)
          @written_text = text
        end

        def warn(error)
          @error_output.puts("ruby-nes: #{error.message}")
        end
      end
    end
  end
end
