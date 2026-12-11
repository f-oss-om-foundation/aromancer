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
        text
        # (
        #   self.word_uuids.any? ? "#{self.word_uuids.map{|word_uuid|
        #     Aromancer::Memory::Dictionary.instance.words[word_uuid].value_display
        #   }.join(",")}>" : ""
        # )
      end

      def serialize!
        {
          timestamp: self.timestamp,
          word_uuids: self.word_uuids.uniq,
          text: self.text,
        }
      end

      def self.deserialized_records(initialize_data)
        raise "invalid initialize_data! #{initialize_data}" unless initialize_data.kind_of?(Array)

        result = {}
        initialize_data.each{|record_data|
          result[record_data["timestamp"].to_s] = Aromancer::Memory::Record.new(
            record_data["text"],
            record_data["word_uuids"],
            timestamp: record_data["timestamp"]
          )
        }
        result
      end

    end
  end
end
