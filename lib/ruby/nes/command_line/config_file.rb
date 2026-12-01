# frozen_string_literal: true

module Ruby
  module Nes
    class CommandLine
      # The text of the window's key config (plan 18, decision 7): the file `--config` names, which must exist, or the
      # default file, which may not, and then the text is empty. Frontends::KeyConfig reads the text, and writes it back
      # from the controls screen (plan 40, decision 1). Off the hot path.
      module ConfigFile
        # Expanded only when read, so a process without a home directory reaches it only when it opens a window.
        DEFAULT_PATH = '~/.config/ruby-nes/config.yml'
        BACKUP_SUFFIX = '.bak'

        # The text of the file at `path`, or of the default file when no path is given; raises SystemCallError when the
        # file given cannot be read.
        def self.text(path, default_path: DEFAULT_PATH)
          return File.read(path) if path

          expanded_path = File.expand_path(default_path)
          return '' unless File.exist?(expanded_path)

          File.read(expanded_path)
        end

        # Writes `text` whole or not at all (Saves::AtomicFile) to the file at `path`, or to the default file when no
        # path is given, creating its folder when missing; a link is followed, so a file kept elsewhere (a dotfiles
        # folder) stays linked. A file there that does not start with KeyConfig::HEADER was written by hand: it is first
        # kept as the file's backup, its name followed by BACKUP_SUFFIX, so the backup is always the last file written by
        # hand. Raises SystemCallError when it cannot.
        def self.write(text, path, default_path: DEFAULT_PATH)
          given = path || File.expand_path(default_path)
          target = File.exist?(given) ? File.realpath(given) : given
          back_up(target)
          Saves::AtomicFile.write(target) { it.write(text) }
        end

        def self.back_up(path)
          return unless File.exist?(path)
          return if File.read(path).start_with?(Frontends::KeyConfig::HEADER)

          FileUtils.copy_file(path, "#{path}#{BACKUP_SUFFIX}")
        end
        private_class_method :back_up
      end
    end
  end
end
