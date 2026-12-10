# frozen_string_literal: true

require 'fileutils'
require 'tmpdir'

RSpec.describe TestRoms::Manifest do
  describe '.load' do
    let(:directory) { Dir.mktmpdir }
    let(:manifest_file) { File.join(directory, 'test_roms.yml') }

    before { File.write(manifest_file, manifest_yaml) }

    after { FileUtils.remove_entry(directory) }

    context 'when the collections are missing' do
      let(:manifest_yaml) do
        <<~YAML
          commit: 95d8f621
          sources:
            - https://upstream.example/roms
          files:
            other/nestest.nes: aaaa
        YAML
      end

      it { expect { described_class.load(manifest_file) }.to raise_error(KeyError, /collections/) }
    end

    context 'with collections' do
      context 'but a collection lacks its commit' do
        let(:manifest_yaml) do
          <<~YAML
            collections:
              - commit: 95d8f621
                sources:
                  - https://upstream.example/roms
                files:
                  other/nestest.nes: aaaa
              - sources:
                  - https://fork.example/mapperel
                files:
                  release-0.02/testroms/M66_P64K_C16K_V.nes: cccc
          YAML
        end

        it { expect { described_class.load(manifest_file) }.to raise_error(KeyError, /commit/) }
      end

      context 'but a collection lacks its sources' do
        let(:manifest_yaml) do
          <<~YAML
            collections:
              - commit: 95d8f621
                sources:
                  - https://upstream.example/roms
                files:
                  other/nestest.nes: aaaa
              - commit: 86d7614b
                files:
                  release-0.02/testroms/M66_P64K_C16K_V.nes: cccc
          YAML
        end

        it { expect { described_class.load(manifest_file) }.to raise_error(KeyError, /sources/) }
      end

      context 'but a collection lacks its files' do
        let(:manifest_yaml) do
          <<~YAML
            collections:
              - commit: 95d8f621
                sources:
                  - https://upstream.example/roms
                files:
                  other/nestest.nes: aaaa
              - commit: 86d7614b
                sources:
                  - https://fork.example/mapperel
          YAML
        end

        it { expect { described_class.load(manifest_file) }.to raise_error(KeyError, /files/) }
      end

      context 'and every collection has its keys' do
        context 'but two collections list the same path' do
          let(:manifest_yaml) do
            <<~YAML
              collections:
                - commit: 95d8f621
                  sources:
                    - https://upstream.example/roms
                  files:
                    other/nestest.nes: aaaa
                - commit: 86d7614b
                  sources:
                    - https://fork.example/mapperel
                  files:
                    other/nestest.nes: cccc
            YAML
          end

          it do
            expect { described_class.load(manifest_file) }
              .to raise_error(TestRoms::DuplicateRomError, %r{other/nestest\.nes})
          end
        end

        context 'but three collections list the same path' do
          let(:manifest_yaml) do
            <<~YAML
              collections:
                - commit: 95d8f621
                  sources:
                    - https://upstream.example/roms
                  files:
                    other/nestest.nes: aaaa
                - commit: 86d7614b
                  sources:
                    - https://fork.example/mapperel
                  files:
                    other/nestest.nes: cccc
                - commit: 4f1e2d3c
                  sources:
                    - https://another.example/roms
                  files:
                    other/nestest.nes: dddd
            YAML
          end

          it do
            expect { described_class.load(manifest_file) }
              .to raise_error(TestRoms::DuplicateRomError, %r{other/nestest\.nes})
          end
        end

        context 'and every path is listed once' do
          let(:manifest_yaml) do
            <<~YAML
              collections:
                - commit: 95d8f621
                  sources:
                    - https://upstream.example/roms
                    - https://mirror.example/roms
                  files:
                    other/nestest.nes: aaaa
                    other/nestest.log: bbbb
                - commit: 86d7614b
                  sources:
                    - https://fork.example/mapperel
                  files:
                    release-0.02/testroms/M66_P64K_C16K_V.nes: cccc
            YAML
          end

          let(:expected_collections) do
            [
              TestRoms::Collection.new(
                commit: '95d8f621',
                sources: ['https://upstream.example/roms', 'https://mirror.example/roms'],
                entries: [
                  TestRoms::Entry.new(path: 'other/nestest.nes', checksum: 'aaaa'),
                  TestRoms::Entry.new(path: 'other/nestest.log', checksum: 'bbbb')
                ]
              ),
              TestRoms::Collection.new(
                commit: '86d7614b',
                sources: ['https://fork.example/mapperel'],
                entries: [TestRoms::Entry.new(path: 'release-0.02/testroms/M66_P64K_C16K_V.nes', checksum: 'cccc')]
              )
            ]
          end

          it "reads each collection's commit, its sources in order and one entry per file" do
            expect(described_class.load(manifest_file).collections).to eq(expected_collections)
          end
        end
      end
    end
  end

  describe '#entries' do
    subject(:manifest) { described_class.new(collections: [community_collection, mapperel_collection]) }

    let(:nestest) { TestRoms::Entry.new(path: 'other/nestest.nes', checksum: 'aaaa') }
    let(:nestest_log) { TestRoms::Entry.new(path: 'other/nestest.log', checksum: 'bbbb') }
    let(:gxrom_rom) { TestRoms::Entry.new(path: 'release-0.02/testroms/M66_P64K_C16K_V.nes', checksum: 'cccc') }
    let(:community_collection) do
      TestRoms::Collection.new(
        commit: '95d8f621',
        sources: ['https://upstream.example/roms'],
        entries: [nestest, nestest_log]
      )
    end
    let(:mapperel_collection) do
      TestRoms::Collection.new(commit: '86d7614b', sources: ['https://fork.example/mapperel'], entries: [gxrom_rom])
    end

    it "returns every collection's entries, collections in order" do
      expect(manifest.entries).to eq([nestest, nestest_log, gxrom_rom])
    end
  end

  describe '#find' do
    subject(:manifest) { described_class.new(collections: [community_collection, mapperel_collection]) }

    let(:nestest) { TestRoms::Entry.new(path: 'other/nestest.nes', checksum: 'aaaa') }
    let(:gxrom_rom) { TestRoms::Entry.new(path: 'release-0.02/testroms/M66_P64K_C16K_V.nes', checksum: 'cccc') }
    let(:community_collection) do
      TestRoms::Collection.new(commit: '95d8f621', sources: ['https://upstream.example/roms'], entries: [nestest])
    end
    let(:mapperel_collection) do
      TestRoms::Collection.new(commit: '86d7614b', sources: ['https://fork.example/mapperel'], entries: [gxrom_rom])
    end

    context 'when no collection lists the path' do
      it do
        expect { manifest.find('other/nestest.txt') }
          .to raise_error(TestRoms::UnknownRomError, %r{other/nestest\.txt})
      end
    end

    context 'when a collection lists the path' do
      context 'and it is the first collection' do
        it 'returns its entry' do
          expect(manifest.find('other/nestest.nes')).to eq(nestest)
        end
      end

      context 'and it is a later collection' do
        it 'returns its entry' do
          expect(manifest.find('release-0.02/testroms/M66_P64K_C16K_V.nes')).to eq(gxrom_rom)
        end
      end
    end
  end

  describe '#urls_for' do
    subject(:manifest) { described_class.new(collections: [community_collection, mapperel_collection]) }

    let(:nestest) { TestRoms::Entry.new(path: 'other/nestest.nes', checksum: 'aaaa') }
    let(:gxrom_rom) { TestRoms::Entry.new(path: 'release-0.02/testroms/M66_P64K_C16K_V.nes', checksum: 'cccc') }
    let(:community_collection) do
      TestRoms::Collection.new(
        commit: '95d8f621',
        sources: ['https://upstream.example/roms', 'https://mirror.example/roms'],
        entries: [nestest]
      )
    end
    let(:mapperel_collection) do
      TestRoms::Collection.new(commit: '86d7614b', sources: ['https://fork.example/mapperel'], entries: [gxrom_rom])
    end

    context 'when no collection lists the entry' do
      let(:unlisted_rom) { TestRoms::Entry.new(path: 'other/nestest.txt', checksum: 'dddd') }

      it do
        expect { manifest.urls_for(unlisted_rom) }.to raise_error(TestRoms::UnknownRomError, %r{other/nestest\.txt})
      end
    end

    context 'when a collection lists the entry' do
      context 'and it is the first collection' do
        let(:expected_urls) do
          [
            'https://upstream.example/roms/95d8f621/other/nestest.nes',
            'https://mirror.example/roms/95d8f621/other/nestest.nes'
          ]
        end

        it "returns that collection's URLs" do
          expect(manifest.urls_for(nestest)).to eq(expected_urls)
        end
      end

      context 'and it is a later collection' do
        let(:expected_urls) { ['https://fork.example/mapperel/86d7614b/release-0.02/testroms/M66_P64K_C16K_V.nes'] }

        it "returns that collection's URLs" do
          expect(manifest.urls_for(gxrom_rom)).to eq(expected_urls)
        end
      end
    end
  end
end
