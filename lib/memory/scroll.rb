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

      attr_accessor :records
      attr_accessor :spoken_words
      attr_accessor :unsigned_sentences
      attr_accessor :current_writable_option


      def initialize
        self.records = {}
        self.spoken_words = []
        self.unsigned_sentences = []
        self.current_writable_option = nil
      end

      def serialize!
        {
          records: self.records,
          spoken_words: self.spoken_words.uniq,
          unsigned_sentences: self.unsigned_sentences.uniq
        }
      end

      def add_record(text)
        self.records[Time.now.to_f.round(6).to_s] = text
      end

      def self.process_sentence(sentence)
        sentence.after_update!
        self.instance.add_record("#{__method__} #{sentence.value_display}")
        if sentence.signature.nil? &&
          !self.instance.unsigned_sentences.include?(sentence.uuid)
          self.instance.add_record("adding #{sentence.value_display} to unsigned_sentences")
          self.instance.unsigned_sentences << sentence.uuid
        elsif !sentence.signature.nil?
          author = Aromancer::Memory::Legend.instance.players.select{|player|
            player.id == sentence.author_id
          }.first
          if !author.nil? &&
            !author.signed_sentences.include?(sentence.uuid)

            self.instance.add_record("adding #{sentence.value_display} to #{author.alias}'s signed_sentences")
            author.signed_sentences << sentence.uuid
            if self.instance.unsigned_sentences.include?(sentence.uuid)
              self.instance.add_record("removing #{sentence.value_display} from #{self.name}'s unsigned_sentences")
              self.instance.unsigned_sentences.delete(sentence.uuid)
            end
          end
        end

        sentence.after_update!

        Aromancer::Storage.instance.clear_cache!
        Aromancer::Api.load_arena
      end

      def self.submit_turn(word, sentence = nil)
        player_unspoken_words = Aromancer::Memory::Legend.instance.turn_player.unspoken_words
        raise "invalid player submission!" unless player_unspoken_words.include?(word.uuid)

        self.instance.add_record(
          "removing #{word.value_display} from #{Aromancer::Memory::Legend.instance.turn_player.alias}'s unspoken_words"
        )
        Aromancer::Memory::Legend.instance.turn_player.unspoken_words.delete(word.uuid)

        if word.mathematica?
          self.instance.add_record(
            "setting #{Aromancer::Memory::Legend.instance.turn_player.alias}'s language to #{word.style}"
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
          self.instance.add_record("adding #{word.value_display} to #{self.name}'s spoken_words")
          self.instance.spoken_words << word.uuid
        end
        self.instance.current_writable_option = nil
        Aromancer::Memory::Legend.toggle_turn_player!
      end
    end
  end
end
