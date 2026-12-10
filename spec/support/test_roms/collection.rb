# frozen_string_literal: true

module TestRoms
  # One collection of test ROMs: a git repository pinned at a commit, the sources serving its raw files (tried in
  # order; any of them serves the same bytes, verified by checksum), and the files the suite takes from it.
  Collection = Data.define(:commit, :sources, :entries) do
    def self.from_document(collection_document)
      entries = collection_document.fetch('files').map { |path, checksum| Entry.new(path:, checksum:) }

      new(commit: collection_document.fetch('commit'), sources: collection_document.fetch('sources'), entries:)
    end

    def urls_for(entry) = sources.map { |source| "#{source}/#{commit}/#{entry.path}" }
  end
end
