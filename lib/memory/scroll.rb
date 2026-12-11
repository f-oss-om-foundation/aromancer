# frozen_string_literal: true

=begin

  memory/scroll.rb

  aromancer scroll.

  by i2097i

=end

module Aromancer
  module Memory
    class Scroll
      include Singleton

      attr_reader :records
      attr_reader :spoken_words
      attr_reader :unsigned_sentences
      attr_accessor :current_writable_option


      def initialize
        @records = {}
        @spoken_words = []
        @unsigned_sentences = []
        self.current_writable_option = nil
      end

      def serialize!
        {
          records: self.records.values.map{|r| r.serialize!},
          spoken_words: self.spoken_words.uniq,
          unsigned_sentences: self.unsigned_sentences.uniq
        }
      end

      def self.serialize_keys
        [
          :records,
          :spoken_words,
          :unsigned_sentences
        ]
      end

      def load(initialize_data)
        raise "invalid initialize_data! #{initialize_data}" unless initialize_data.kind_of?(Hash)

        @records = Aromancer::Memory::Record.deserialized_records(initialize_data["records"])
        @spoken_words = initialize_data["spoken_words"] || []
        @unsigned_sentences = initialize_data["unsigned_sentences"] || []
      end

      def add_record(text, word_uuids = [])
        new_record = Aromancer::Memory::Record.new(text, word_uuids.dup)
        raise "invalid record! #{word_uuids} #{text} #{new_record}" if self.records.keys.include?(new_record.timestamp.to_s)
        self.records[new_record.timestamp.to_s] = new_record
      end

      def self.process_sentence(sentence)
        sentence.after_update!
        self.instance.add_record(
          "#{__method__} #{sentence.value_display}",
          sentence.word_uuids
        )
        if sentence.signature.nil? &&
          !self.instance.unsigned_sentences.include?(sentence.uuid)
          self.instance.add_record(
            "adding #{sentence.value_display} to unsigned_sentences",
            sentence.word_uuids
          )
          self.instance.unsigned_sentences << sentence.uuid
        elsif !sentence.signature.nil?
          author = Aromancer::Memory::Legend.instance.players.select{|player|
            player.id == sentence.author_id
          }.first
          if !author.nil? &&
            !author.signed_sentences.include?(sentence.uuid)

            self.instance.add_record(
              "adding #{sentence.value_display} to #{author.alias}'s signed_sentences",
              sentence.word_uuids
            )
            author.signed_sentences << sentence.uuid
            if self.instance.unsigned_sentences.include?(sentence.uuid)
              self.instance.add_record(
                "removing #{sentence.value_display} from #{self.name}'s unsigned_sentences",
                sentence.word_uuids
              )
              self.instance.unsigned_sentences.delete(sentence.uuid)
            end
          end
        end

        sentence.after_update!

        Aromancer::Memory::Dictionary.instance.sentences[sentence.uuid] = sentence
        Aromancer::Storage.instance.clear_cache!
        Aromancer::Api.load_arena
      end

      def self.submit_turn(word, sentence = nil)
        player_unspoken_words = Aromancer::Memory::Legend.instance.turn_player.unspoken_words
        raise "invalid player submission!" unless player_unspoken_words.include?(word.uuid)

        Aromancer::Memory::Legend.instance.state_mutex.synchronize do
          self.instance.add_record(
            "removing #{word.value_display} from #{Aromancer::Memory::Legend.instance.turn_player.alias}'s unspoken_words",
            [word.uuid]
          )
          Aromancer::Memory::Legend.instance.turn_player.unspoken_words.delete(word.uuid)

          if word.mathematica?
            self.instance.add_record(
              "setting #{Aromancer::Memory::Legend.instance.turn_player.alias}'s language to #{word.style}",
              [word.uuid]
            )
            Aromancer::Memory::Legend.instance.turn_player.mathematica_uuid = word.uuid
          elsif !sentence.nil?
            # unset language override if sentence is present
            if !Aromancer::Memory::Legend.instance.turn_player.current_language.nil?
              self.instance.add_record(
                "resetting #{Aromancer::Memory::Legend.instance.turn_player.alias}'s language to :plus"
              )
              Aromancer::Memory::Legend.instance.turn_player.mathematica_uuid = nil
            end
            self.process_sentence(sentence)
          elsif !self.instance.spoken_words.include?(word.uuid)
            self.instance.add_record(
              "adding #{word.value_display} to #{self.name}'s spoken_words",
              [word.uuid]
            )
            self.instance.spoken_words << word.uuid
          end
          self.instance.current_writable_option = nil
        end
        Aromancer::Memory::Legend.toggle_turn_player!
      end
    end
  end
end
