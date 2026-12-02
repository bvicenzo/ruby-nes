# frozen_string_literal: true

module Ruby
  module Nes
    module Frontends
      # The window's sound level as the player sets it (plan 41): a level from 0, silent, to MAXIMUM_LEVEL, the full
      # level of the APU mixer's output the window played at before it had a volume
      # (https://www.nesdev.org/wiki/APU_Mixer), and whether it is muted. The audio stream applies its `gain` (decision
      # 1), on a perceptual curve, the level's fraction squared, so each step sounds like the same change (decision 2).
      # Muting keeps the level, and stepping down or up while muted unmutes (decision 3); the config file keeps the
      # level only (decision 10). Off the hot path: once per hotkey press or change on the settings screen.
      Volume = Data.define(:level, :muted)

      class Volume
        MAXIMUM_LEVEL = 10
        PERCENT_PER_LEVEL = 100 / MAXIMUM_LEVEL
        # The hotkeys' actions (Frontends::Hotkeys) to what each does to a volume.
        ACTIONS = { volume_down: :down, volume_up: :up, mute: :mute }.freeze
        MUTED = 'Muted'

        def initialize(level:, muted: false) = super

        # One level lower, down to 0, unmuted.
        def down = step(-1)

        # One level higher, up to MAXIMUM_LEVEL, unmuted.
        def up = step(1)

        # Muted, or unmuted when it was, at the same level.
        def mute = with(muted: !muted)

        # The volume after a hotkey's action, a key of ACTIONS; raises KeyError for any other action.
        def after(action) = ACTIONS.fetch(action).to_proc.call(self)

        # The factor the audio stream scales its samples by: 0.0 muted, else the level's fraction squared.
        def gain = muted ? 0.0 : level.fdiv(MAXIMUM_LEVEL)**2

        # The level as the player sees it and the config file writes it, 0-100, muted or not.
        def percent = level * PERCENT_PER_LEVEL

        # The window's notice: "Volume 70%", or "Muted".
        def to_s = muted ? MUTED : "Volume #{percent}%"

        private

        def step(by) = with(level: (level + by).clamp(0, MAXIMUM_LEVEL), muted: false)
      end

      Volume::FULL = Volume.new(level: Volume::MAXIMUM_LEVEL)
    end
  end
end
