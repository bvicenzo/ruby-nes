# frozen_string_literal: true

require_relative '../audio'
require_relative 'base'

module Ruby
  module Nes
    module Frontends
      # The short tone the settings screen plays as VOLUME changes (plan 41, decision 5), so the level just set can be
      # judged over the silence of the menus: a square wave of the APU's pulse kind
      # (https://www.nesdev.org/wiki/APU_Pulse) at FREQUENCY, at the level of one pulse channel at its full volume as
      # the game carries it, pulse_table[15] (https://www.nesdev.org/wiki/APU_Mixer), half of it either side of zero, as
      # the output's high-pass centres a square. At 480 Hz and 48 kHz a period is 100 samples, so a frame of 800 holds
      # whole periods and one CHUNK serves every frame of it. The window's volume applies to it as to everything else.
      # Off the hot path: once per menu frame.
      class Tone
        FREQUENCY = 480
        FRAMES = 6
        FULL_PULSE = 15
        SAMPLES_PER_PERIOD = Audio::SAMPLE_RATE / FREQUENCY
        HALF_PERIOD = SAMPLES_PER_PERIOD / 2
        LEVEL = (Apu::Mixer::PULSE_TABLE.fetch(FULL_PULSE) / 2 * Audio::OutputStage::FULL_SCALE).round
        CHUNK = Array.new(Base::SAMPLES_PER_FRAME) { it % SAMPLES_PER_PERIOD < HALF_PERIOD ? LEVEL : -LEVEL }.freeze

        def initialize
          @frames_left = 0
        end

        # Sounds for FRAMES frames from now, over again if it sounds.
        def start
          @frames_left = FRAMES
        end

        # A frame of the tone, CHUNK, while it sounds, counting the frame; nil once it is over or before it starts.
        def samples
          return unless @frames_left.positive?

          @frames_left -= 1
          CHUNK
        end
      end
    end
  end
end
