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

      attr_accessor :spoken_words
      attr_accessor :unsigned_sentences
      attr_accessor :current_writable_option

      def initialize
        self.spoken_words = []
        self.unsigned_sentences = []
        self.current_writable_option = nil
      end

      def self.submit_turn(word, sentence = nil)
        player_unspoken_words = Aromancer::Memory::Legend.instance.turn_player.unspoken_words
        raise "invalid player submission!" unless player_unspoken_words.include?(word.uuid)

        if word.mathematica?
          Aromancer::Memory::Legend.instance.turn_player.mathematica_uuid = word.uuid
          Aromancer::Memory::Legend.instance.turn_player.unspoken_words.delete(word.uuid)
        elsif !sentence.nil?
          # unset language override if sentence is present
          if !Aromancer::Memory::Legend.instance.turn_player.current_language.nil?
            Aromancer::Memory::Legend.instance.turn_player.mathematica_uuid = nil
          end
          sentence.configure_value!
        else
          self.instance.spoken_words << Aromancer::Memory::Legend.instance.turn_player.unspoken_words.delete(word.uuid)
        end

        Aromancer::Memory::Legend.toggle_turn_player!
      end
    end
  end
end
