# frozen_string_literal: true

require 'socket'
require 'fileutils'
require 'tmpdir'

# Hyprland's IPC socket for the screen kept awake (plan 42): a Unix socket where Hyprland keeps it, under a runtime
# directory of its own (`<runtime directory>/hypr/<instance>/.socket.sock`), that takes each request and gives
# `answer`, as Hyprland does, then closes the connection. `answer` is the text for every request, or a Hash of the
# text for each request; with nil it keeps the connection open and says nothing, as a wedged compositor would.
#
#   hyprland = FakeHyprland.new(answer: 'ok')
#   hyprland = FakeHyprland.new(answer: { 'dispatch forceidle 0' => 'ok', 'dispatch hl.dsp.force_idle(0)' => 'no' })
#   hyprland.runtime_directory  # XDG_RUNTIME_DIR; INSTANCE is HYPRLAND_INSTANCE_SIGNATURE
#   hyprland.socket_path        # where the requests go
#   hyprland.requests           # the requests' text, in order, as they came so far
#   hyprland.close              # removes the socket and its directories, as a Hyprland that quits
class FakeHyprland
  INSTANCE = 'efb50993_1796303982_1646537876'
  # Hyprland's requests are one short line.
  REQUEST_LIMIT = 4096

  attr_reader :runtime_directory, :socket_path

  def initialize(answer:)
    @runtime_directory = Dir.mktmpdir('ruby-nes-hyprland')
    instance_directory = File.join(@runtime_directory, 'hypr', INSTANCE)
    FileUtils.mkdir_p(instance_directory)
    @socket_path = File.join(instance_directory, '.socket.sock')
    @server = UNIXServer.new(@socket_path)
    @requests = []
    @connections = []
    @thread = Thread.new { loop { serve(answer) } }
  end

  def requests = @requests.dup

  # Closing again does nothing.
  def close
    return if @server.closed?

    @thread.kill
    @connections.each(&:close)
    @server.close
    FileUtils.remove_entry(@runtime_directory)
  end

  private

  def serve(answer)
    connection = @server.accept
    @connections << connection
    request = connection.readpartial(REQUEST_LIMIT)
    @requests << request
    return unless answer

    connection.write(answer.is_a?(Hash) ? answer.fetch(request) : answer)
    connection.close
  end
end
