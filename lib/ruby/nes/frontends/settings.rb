# frozen_string_literal: true

require_relative 'key_config'
require_relative 'screens'

module Ruby
  module Nes
    module Frontends
      # The controls screen (plan 40), reached from the pause menu and the ROM list's menu: every controller button and
      # hotkey with its keys or its gamepad buttons, one page per device, rebound by choosing one and pressing the new
      # input. Its screen is an NES frame composed in Ruby, as the other menus' (plan 38). Off the hot path: once per
      # menu frame.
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
