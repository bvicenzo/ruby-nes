# frozen_string_literal: true

require_relative 'config'
require_relative 'screens'

module Ruby
  module Nes
    module Frontends
      # The controls screen (plan 40), reached from the pause menu and the ROM list's menu: every controller button and
      # hotkey with its keys or its gamepad buttons, one page per device, rebound by choosing one and pressing the new
      # input; and the settings screen beside it (plan 41, Settings::Panel): the volume and the window's video options.
      # Their screens are NES frames composed in Ruby, as the other menus' (plan 38). Off the hot path: once per menu
      # frame.
      module Settings
      end
    end
  end
end

require_relative 'settings/bindings'
require_relative 'settings/capture'
require_relative 'settings/input_names'
require_relative 'settings/menu'
require_relative 'settings/screen'
require_relative 'settings/editor'
require_relative 'settings/dial'
require_relative 'settings/choice'
require_relative 'settings/video'
require_relative 'settings/panel'
