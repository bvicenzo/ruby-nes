# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      # Where the raylib-bindings gem keeps the raylib library of its platform build (plan 17): in its lib/ directory,
      # named by processor on macOS and Linux (libraylib.x86_64.dylib, libraylib.aarch64.so) and libraylib.dll on
      # Windows (the gem's x64-mingw build), as the gem's files show for 0.8.4; and how it is attached to the gem's
      # bindings, failing loudly where the gem only warns (plan 49). Kept apart from Frontends::Raylib so it needs no
      # gem to load.
      module RaylibLibrary
        # The library file is there but does not open: the fix is on the system, not in the bundle.
        class OpenError < LoadError; end

        WINDOWS_FILE = 'libraylib.dll'
        # A function the bindings define once the library is open: until then, they answer none.
        ATTACHED_FUNCTION = :InitWindow
        # The operating system as RbConfig's host_os names it, to the library's file extension.
        EXTENSIONS = { /darwin/ => 'dylib', /linux/ => 'so' }.freeze
        WINDOWS = /mingw|mswin/

        def self.path(gem_directory:, host_os:, host_cpu:)
          File.join(gem_directory, 'lib', file_name(host_os, host_cpu))
        end

        # Attaches the library at `path` to `bindings`, the gem's ::Raylib, before any call: a missing file is a
        # LoadError. The gem's load_lib only warns when the library cannot be opened (a library it links against
        # missing, as libOpenGL.so.0 on a bare Linux), leaving the bindings without functions: here that is an OpenError
        # (plan 49, decision 7).
        def self.attach(path, bindings:)
          raise LoadError, "the raylib library is missing: #{path}" unless File.exist?(path)

          bindings.load_lib(path)
          return if bindings.respond_to?(ATTACHED_FUNCTION)

          raise(
            OpenError,
            "the raylib library could not be opened: #{path} (a library it links against may be missing from the " \
            'system, such as libOpenGL.so.0; raylib-bindings warns which)'
          )
        end

        def self.file_name(host_os, host_cpu)
          return WINDOWS_FILE if host_os.match?(WINDOWS)

          extension = EXTENSIONS.find { |system, _extension| host_os.match?(system) }&.last
          raise LoadError, "raylib-bindings ships no raylib library for #{host_os}" unless extension

          "libraylib.#{host_cpu}.#{extension}"
        end

        private_class_method :file_name
      end
    end
  end
end
