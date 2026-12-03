# frozen_string_literal: true

# A session bus of the specs' own, for the window's D-Bus idle inhibition (plan 42, decision 1): a `dbus-daemon`
# started for the example, and a fake org.freedesktop.ScreenSaver served on it by ruby-dbus, so the strategy talks to a
# real bus without touching the desktop's. A group that needs it is tagged `:session_bus` and is skipped when there
# is no `dbus-daemon`; ruby-dbus is in the optional `frontends` Gemfile group, so the group also names its file with
# `frontend_library:`, and without the gem nothing below the first module is defined.
#
#   bus = PrivateSessionBus.new
#   screen_saver = bus.serve(FakeScreenSaver.new)
#   bus.address            # DBUS_SESSION_BUS_ADDRESS for the client
#   screen_saver.calls     # [[:Inhibit, 'ruby-nes', 'Playing a game'], [:UnInhibit, 7]]
#   bus.close
module SessionBusDaemon
  EXECUTABLE = 'dbus-daemon'

  def self.available?
    ENV.fetch('PATH', '').split(File::PATH_SEPARATOR).any? { File.executable?(File.join(it, EXECUTABLE)) }
  end
end

RSpec.configure do |config|
  config.before(:context, :session_bus) do
    skip("#{SessionBusDaemon::EXECUTABLE} is not installed") unless SessionBusDaemon.available?
  end
end

begin
  require 'dbus'
rescue LoadError
  return
end

# The ScreenSaver's two methods (https://specifications.freedesktop.org/idle-inhibit-spec/latest/), recording each call;
# Inhibit answers COOKIE. The methods named in `refusing` answer with a D-Bus error instead; those named in `vanishing`
# stop the bus that serves it before answering, as a session that ends meanwhile; those named in `stalling` never
# answer, as GNOME's proxy when gnome-session fails (https://bugzilla.gnome.org/show_bug.cgi?id=721054).
class FakeScreenSaver < DBus::Object
  PATH = '/org/freedesktop/ScreenSaver'
  NAME = 'org.freedesktop.ScreenSaver'
  COOKIE = 7
  REFUSAL = 'org.freedesktop.DBus.Error.Failed'

  attr_reader :calls

  def initialize(refusing: [], vanishing: [], stalling: [])
    super(PATH)
    @refusing = refusing
    @vanishing = vanishing
    @stalling = stalling
    @calls = []
  end

  # What stops the bus that serves it: given by PrivateSessionBus#serve.
  def on_vanish(&stop) = (@stop = stop)

  dbus_interface NAME do
    dbus_method :Inhibit, 'in application_name:s, in reason_for_inhibit:s, out cookie:u' do |application, reason|
      answer([:Inhibit, application, reason]) { [COOKIE] }
    end
    dbus_method :UnInhibit, 'in cookie:u' do |cookie|
      answer([:UnInhibit, cookie]) { [] }
    end
  end

  private

  def answer(call)
    @calls << call
    @stop.call if @vanishing.include?(call.first)
    sleep if @stalling.include?(call.first)
    raise DBus.error(REFUSAL), 'refused' if @refusing.include?(call.first)

    yield
  end
end

# The `dbus-daemon` of one example, serving what it is given on a connection of its own, in a thread.
class PrivateSessionBus
  attr_reader :address

  def initialize
    @daemon = IO.popen([SessionBusDaemon::EXECUTABLE, '--session', '--nofork', '--print-address=1'], 'r')
    @address = @daemon.gets.strip
    @loop = DBus::Main.new
  end

  # Serves `screen_saver` under its well-known name; returns it.
  def serve(screen_saver)
    bus = DBus::RemoteBus.new(@address)
    bus.object_server.export(screen_saver)
    bus.request_name(FakeScreenSaver::NAME)
    screen_saver.on_vanish { Process.kill('TERM', @daemon.pid) }
    @loop << bus
    @thread = Thread.new { @loop.run }
    # A bus stopped by a vanishing method leaves this thread a broken pipe: expected, not worth a backtrace.
    @thread.report_on_exception = false
    screen_saver
  end

  # Stops the daemon, as a session that ends does; closing again does nothing.
  def close
    return if @daemon.closed?

    @loop.quit
    @thread&.kill
    Process.kill('TERM', @daemon.pid)
    @daemon.close
  end
end
