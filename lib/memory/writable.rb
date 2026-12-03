# frozen_string_literal: true

=begin

  memory/writable.rb

  aromancer word writable.

  by i2097i

=end

module Aromancer
  module Memory
    class Writable

      attr_reader :uuid
      attr_accessor :word_uuid
      attr_accessor :writable_options

      def initialize(word_uuid)
        @uuid = FDot::Based.generate_uuid
        self.word_uuid = word_uuid
        self.writable_options = {}
      end

      def write!
        Aromancer::Memory::Scroll.submit_turn(
          Aromancer::Memory::Dictionary.instance.words[self.word_uuid]
        )
      end

      def create_writable_option(payload)
        option = Aromancer::Memory::WritableOption.new(payload)
        self.writable_options[option.uuid] = option
        option
      end

    end
  end
end
