# frozen_string_literal: true

# raylib-bindings' ::Raylib module as Frontends::RaylibLibrary.attach sees it, so its specs need no optional gem: its
# `load_lib` opens only the library at `opening` and then defines InitWindow, one of the functions the gem defines once
# the library opens (raylib-bindings 0.8.5, lib/raylib_main.rb); any other path it cannot open, and, as the gem, it
# raises nothing then (lib/raylib.rb: the LoadError is only warned). The name is the gem's, not the production
# constant's, so a constant naming a function the gem lacks fails here. `loaded_paths` says what it was asked to load.
class FakeRaylibBindings
  attr_reader :loaded_paths

  def initialize(opening: nil)
    @opening = opening
    @loaded_paths = []
  end

  def load_lib(path)
    @loaded_paths << path
    # rubocop:disable-next Naming/MethodName
    define_singleton_method(:InitWindow) { nil } if path == @opening
  end
end
