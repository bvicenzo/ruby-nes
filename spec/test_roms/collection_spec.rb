# frozen_string_literal: true

RSpec.describe TestRoms::Collection do
  describe '#urls_for' do
    subject(:collection) { described_class.new(commit: '95d8f621', sources:, entries: [nestest]) }

    let(:sources) { ['https://upstream.example/roms', 'https://mirror.example/roms'] }
    let(:nestest) { TestRoms::Entry.new(path: 'other/nestest.nes', checksum: 'aaaa') }

    let(:expected_urls) do
      [
        'https://upstream.example/roms/95d8f621/other/nestest.nes',
        'https://mirror.example/roms/95d8f621/other/nestest.nes'
      ]
    end

    it "returns one URL per source, in source order, at the collection's commit" do
      expect(collection.urls_for(nestest)).to eq(expected_urls)
    end
  end
end
