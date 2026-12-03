# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      # The ways the window asks the system to keep the screen awake (plan 42, decision 1), each an inhibitor that
      # answers `inhibit` as play starts, `renew` while it goes on and `uninhibit` as it stops: Hyprland's idle timers
      # (IdleInhibitors::Hyprland), the D-Bus ScreenSaver of other Linux desktops (IdleInhibitors::ScreenSaver), or
      # IdleInhibitors::NoInhibitor. macOS and Windows are a documented gap (decision 3). Off the hot path: asked once
      # per frame at most.
      module IdleInhibitors
        # A way cannot be used (no socket, no answer, a refusal, the bus gone): the message says why.
        class Unavailable < Error; end

        # The D-Bus strategy needs the ruby-dbus gem, in the optional `frontends` Gemfile group: loaded only here.
        SCREEN_SAVER_LIBRARY = File.expand_path('idle_inhibitors/screen_saver', __dir__)

        # The inhibitor for the window: NoInhibitor when `enabled` is false (the config's `video: keep_awake:`,
        # decision 4); Hyprland's when `environment` (ENV, or a Hash in its place) names a Hyprland instance whose
        # socket is there (Hyprland.connect); else the session bus's ScreenSaver when `screen_saver_library` loads and
        # the bus serves it (ScreenSaver.connect); else NoInhibitor. A way found is Guarded, its failure said on
        # `error_output`.
        def self.for(enabled:, environment:, error_output:, screen_saver_library: SCREEN_SAVER_LIBRARY)
          return NoInhibitor unless enabled

          strategy = Hyprland.connect(environment) || screen_saver(environment, screen_saver_library)
          strategy ? Guarded.new(strategy, error_output:) : NoInhibitor
        end

        def self.screen_saver(environment, library)
          require library
          ScreenSaver.connect(environment)
        rescue LoadError
          nil
        end

        private_class_method :screen_saver
      end
    end
  end
end

require_relative 'idle_inhibitors/no_inhibitor'
require_relative 'idle_inhibitors/guarded'
require_relative 'idle_inhibitors/hyprland'
