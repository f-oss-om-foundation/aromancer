# frozen_string_literal: true

=begin

  memory/record.rb

  aromancer record.

  by i2097i

=end

module Aromancer
  module Memory
    class Record
      attr_reader :timestamp
      attr_reader :word_uuids
      attr_reader :text

      def initialize(text, word_uuids = [], timestamp: nil)
        @timestamp = timestamp || Time.now.to_f
        @text = text
        @word_uuids = word_uuids
      end

      def to_s
        "[#{timestamp}]".ljust(timestamp.to_s.length + 11) +
        text +
        (
          self.word_uuids.any? ? "[#{self.word_uuids.map{|word_uuid|
            Aromancer::Memory::Dictionary.instance.words[word_uuid].value_display
          }.join(",")}]" : ""
        )
      end

      def serialize!
        {
          timestamp: self.timestamp,
          word_uuids: self.word_uuids.uniq,
          text: self.text,
        }
      end

    end
  end
end
