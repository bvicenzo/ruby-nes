# frozen_string_literal: true

RSpec.describe TypeSeeds do
  describe '#mismatches' do
    context 'when no object of a seeded class is reached' do
      subject(:seeds) { described_class.new("class Ruby::Nes::Cpu::IrqLine\n  @sources: Integer\nend\n") }

      let(:detector) { Ruby::Nes::Cpu::NmiDetector.new }

      it 'names the class' do
        expect(seeds.mismatches(detector)).to eq(['Ruby::Nes::Cpu::IrqLine is not reached'])
      end
    end

    context 'when an object of the seeded class is reached' do
      context 'but it has no variable of the seeded name' do
        subject(:seeds) { described_class.new("class Ruby::Nes::Cpu::NmiDetector\n  @edge: Integer\nend\n") }

        let(:detector) { Ruby::Nes::Cpu::NmiDetector.new }

        it 'names the variable' do
          expect(seeds.mismatches(detector)).to eq(['Ruby::Nes::Cpu::NmiDetector has no @edge'])
        end
      end

      context 'and it has the variable' do
        context 'but it holds a value of another class' do
          subject(:seeds) { described_class.new("class Ruby::Nes::Cpu::NmiDetector\n  @line: Integer\nend\n") }

          let(:detector) { Ruby::Nes::Cpu::NmiDetector.new }

          it 'says what is seeded and what is held' do
            expect(seeds.mismatches(detector)).to eq(['Ruby::Nes::Cpu::NmiDetector @line: Integer holds false'])
          end
        end

        context 'but one element of its list is of another class' do
          subject(:seeds) do
            described_class.new("class Ruby::Nes::PpuBus::PaletteRam\n  @entries: Array[Integer]\nend\n")
          end

          let(:palette_ram) { Ruby::Nes::PpuBus::PaletteRam.new }

          before { palette_ram.instance_variable_set(:@entries, [0, nil]) }

          it 'says what is seeded and what is held' do
            expect(seeds.mismatches(palette_ram))
              .to eq(['Ruby::Nes::PpuBus::PaletteRam @entries: Array[Integer] holds [0, nil]'])
          end
        end

        context 'but it holds nil and nil is not seeded' do
          subject(:seeds) do
            described_class.new("class Ruby::Nes::PpuBus::PaletteRam\n  @observer: Ruby::Nes::Ppu::Picture\nend\n")
          end

          let(:palette_ram) { Ruby::Nes::PpuBus::PaletteRam.new(observer: nil) }

          it 'says what is seeded and what is held' do
            expect(seeds.mismatches(palette_ram))
              .to eq(['Ruby::Nes::PpuBus::PaletteRam @observer: Ruby::Nes::Ppu::Picture holds nil'])
          end
        end

        context 'and it holds nil and nil is seeded' do
          subject(:seeds) do
            described_class.new("class Ruby::Nes::PpuBus::PaletteRam\n  @observer: Ruby::Nes::Ppu::Picture?\nend\n")
          end

          let(:palette_ram) { Ruby::Nes::PpuBus::PaletteRam.new(observer: nil) }

          it 'finds none' do
            expect(seeds.mismatches(palette_ram)).to eq([])
          end
        end

        context 'but only the first of the blocks that open its class seeds the variable' do
          subject(:seeds) do
            described_class.new(<<~RBS)
              class Ruby::Nes::Cpu::NmiDetector
                @line: Integer
              end

              class Ruby::Nes::Cpu::NmiDetector
                @edge_cycle: Integer
              end
            RBS
          end

          let(:detector) { Ruby::Nes::Cpu::NmiDetector.new }

          it 'says what is seeded and what is held' do
            expect(seeds.mismatches(detector)).to eq(['Ruby::Nes::Cpu::NmiDetector @line: Integer holds false'])
          end
        end

        context 'and an object behind another holds what is seeded' do
          subject(:seeds) do
            described_class.new(<<~RBS)
              module Ruby
                module Nes
                  class Cpu
                    class InterruptLines
                      @nmi_detector: Ruby::Nes::Cpu::NmiDetector
                    end

                    class NmiDetector
                      @line: bool
                      @edge_cycle: Integer
                    end
                  end
                end
              end
            RBS
          end

          let(:interrupt_lines) { Ruby::Nes::Cpu::InterruptLines.new(status: Ruby::Nes::Cpu::Status.new) }

          it 'finds none' do
            expect(seeds.mismatches(interrupt_lines)).to eq([])
          end
        end
      end
    end
  end
end
