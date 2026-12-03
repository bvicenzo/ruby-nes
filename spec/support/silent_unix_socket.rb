# frozen_string_literal: true

require 'socket'
require 'fileutils'
require 'tmpdir'

# A Unix socket that takes connections and never says a word, as a wedged service would: a session bus whose daemon
# hangs, for the window's D-Bus idle inhibition (plan 42, decision 8).
#
#   socket = SilentUnixSocket.new
#   socket.path   # where clients connect
#   socket.close  # removes it
class SilentUnixSocket
  attr_reader :path

  def initialize
    @directory = Dir.mktmpdir('ruby-nes-silent')
    @path = File.join(@directory, 'socket')
    @server = UNIXServer.new(@path)
    @connections = []
    @thread = Thread.new { loop { @connections << @server.accept } }
  end

  def close
    @thread.kill
    @connections.each(&:close)
    @server.close
    FileUtils.remove_entry(@directory)
  end
end
