# frozen_string_literal: true

if ENV['COVERAGE']
  require 'simplecov'

  SimpleCov.start do
    enable_coverage :branch
    primary_coverage :branch
    # The default "test_frameworks" profile skips all of spec/. Specs are not measured, but the test tooling in
    # spec/support/ is, so the other default profiles are reloaded and spec/ is skipped except for support/.
    filters.clear
    load_profile 'bundler_filter'
    load_profile 'hidden_filter'
    load_profile 'root_filter'
    add_filter %r{\Aspec/(?!support/)}
  end
end

require 'ruby/nes'
require_relative 'support/browser_roms'
require_relative 'support/cartridges'
require_relative 'support/fake_borderless_window'
require_relative 'support/fake_hyprland'
require_relative 'support/fake_raylib_bindings'
require_relative 'support/constant_samples'
require_relative 'support/flat_bus'
require_relative 'support/frame_region'
require_relative 'support/palette_entry_picture'
require_relative 'support/private_session_bus'
require_relative 'support/frontend_libraries'
require_relative 'support/hex_dump'
# After hex_dump: the blargg programs are written as hex dumps.
require_relative 'support/blargg'
require_relative 'support/holy_mapperel'
require_relative 'support/holy_mapperel_screen'
require_relative 'support/local_roms'
require_relative 'support/mmc1_programmer'
require_relative 'support/nestest'
require_relative 'support/oam_contents'
require_relative 'support/raylib_canvas'
require_relative 'support/range_log'
require_relative 'support/recorded_play'
require_relative 'support/schedule_lines'
require_relative 'support/scripted_play'
require_relative 'support/screen_text'
require_relative 'support/shape_samples'
require_relative 'support/signals'
require_relative 'support/silent_unix_socket'
require_relative 'support/test_roms'
require_relative 'support/type_seeds'
require_relative 'support/waveforms'

RSpec.configure do |config|
  # Enable flags like --only-failures and --next-failure
  config.example_status_persistence_file_path = '.rspec_status'

  # Disable RSpec exposing methods globally on `Module` and `main`
  config.disable_monkey_patching!

  # Groups tagged with `test_rom:` are skipped when their ROMs have not been fetched (`rake test_roms:fetch`).
  TestRoms::ExampleGroups.install(config, requirement: TestRoms.requirement)

  # Groups tagged with `local_rom:` are skipped when the user's own dump is not under roms/.
  LocalRoms.install(config, directory: LocalRoms::DIRECTORY)

  # Groups tagged with `frontend_library:` are skipped when that windowed backend's gem is not installed (plan 17).
  FrontendLibraries.install(config)

  # Examples tagged `slow: true` run a test ROM for seconds; they run only with SLOW=1, which CI always sets (plan 12,
  # decision 6).
  config.filter_run_excluding(slow: true) unless ENV['SLOW'] == '1'

  config.expect_with :rspec do |expectations|
    expectations.syntax = :expect
    expectations.include_chain_clauses_in_custom_matcher_descriptions = true
  end

  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end

  config.shared_context_metadata_behavior = :apply_to_host_groups
  config.filter_run_when_matching :focus
  config.order = :random
  Kernel.srand config.seed
end
