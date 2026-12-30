# frozen_string_literal: true

source 'https://rubygems.org'

# Specify your gem's dependencies in ruby-nes.gemspec
gemspec

group :development, :test do
  gem 'irb'
  gem 'rake', '>= 13.0'
  # Parses the type seeds of spinel/sig in the specs (plan 54).
  gem 'rbs'
  gem 'rspec', '~> 3.13'
  gem 'rubocop', require: false
  gem 'rubocop-rake', require: false
  gem 'rubocop-rspec', require: false
  gem 'rubocop-vicenzo', require: false
  gem 'simplecov', require: false
  # The sampling profiler of plan 25 (`rake bench:profile`).
  gem 'vernier', require: false
end

# The windowed backend chosen by plan 17 (raylib); the core never requires it. Install with
# `bundle config set --local with frontends`.
group :frontends, optional: true do
  gem 'raylib-bindings', '~> 0.8.4', require: false
  # The screen kept awake off Hyprland, through org.freedesktop.ScreenSaver on the session bus (plan 42).
  gem 'ruby-dbus', '~> 0.25.0', require: false
end
