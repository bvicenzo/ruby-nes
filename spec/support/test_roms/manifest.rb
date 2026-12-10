# frozen_string_literal: true

require 'yaml'

module TestRoms
  # A path that the manifest does not list: a typo in a spec's `test_rom:` metadata, never a ROM to skip.
  class UnknownRomError < StandardError; end

  # A path listed by more than one collection: each would be fetched to the same file under the test ROM directory.
  class DuplicateRomError < StandardError; end

  # The list of test ROMs the suite uses: the collections they come from (plan 46, decision 4), each pinned at its own
  # commit and served by its own sources. A path is the same inside its collection and under the local directory.
  Manifest = Data.define(:collections) do
    def self.load(file_path)
      manifest_document = YAML.safe_load_file(file_path)
      collections = manifest_document.fetch('collections').map { Collection.from_document(it) }
      paths = collections.flat_map { |collection| collection.entries.map(&:path) }
      duplicate_path, = paths.tally.find { |_path, count| count > 1 }
      raise DuplicateRomError, "#{duplicate_path} is listed by more than one collection" if duplicate_path

      new(collections:)
    end

    def entries = collections.flat_map(&:entries)

    def find(path)
      entries.find { |entry| entry.path == path } or raise UnknownRomError, "#{path} is not listed in the manifest"
    end

    # The URLs of the collection that lists `entry`, never another's commit or sources.
    def urls_for(entry)
      collection = collections.find { it.entries.include?(entry) }
      raise UnknownRomError, "#{entry.path} is not listed in the manifest" unless collection

      collection.urls_for(entry)
    end
  end
end
