# frozen_string_literal: true

require_relative '../bench/spinel_benchmark'

# The Spinel AOT experiment (plans 26 and 54): Spinel releases built under tmp/spinel, which `rake bench:spinel`
# compiles the programs of spinel/ with. Nothing here runs in CI (plan 26, out of scope).
namespace :spinel do
  pinned = SpinelBenchmark::Release::PINNED

  desc(
    "Download a Spinel release (#{pinned} unless given) and build it under tmp/spinel, with every core (2 minutes " \
    'to a quarter of an hour, depending on the machine and the release)'
  )
  task :fetch, [:release] do |_task, arguments|
    require 'etc'
    require 'tmpdir'

    release = SpinelBenchmark::Release.new(name: arguments[:release] || pinned)
    Dir.mktmpdir do |download_directory|
      download = File.join(download_directory, File.basename(release.archive_url))
      sh 'curl', '--fail', '--silent', '--show-error', '--location', '--output', download, release.archive_url
      sh 'tar', '-xJf', download, '-C', download_directory
      FileUtils.rm_rf(release.directory)
      FileUtils.mkdir_p(release.root)
      FileUtils.mv(File.join(download_directory, "spinel-#{release.name}"), release.directory)
    end
    # The release archive records its revision in .spinel-dist, but the build asks git first, which would answer with
    # this repository's commit: the ceiling stops git from looking above tmp/spinel.
    sh({ 'GIT_CEILING_DIRECTORIES' => release.root }, 'make', '-C', release.directory, "-j#{Etc.nprocessors}")
    sh release.compiler, '--version'
    release.finish_build
  end
end
