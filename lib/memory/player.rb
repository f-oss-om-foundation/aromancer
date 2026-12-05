# frozen_string_literal: true

=begin

  memory/player.rb

  aromancer memory player.

  by i2097i

=end

module Aromancer
  module Memory
    class Player
      include Singleton

      attr_accessor :status
      attr_accessor :active_legend_id
      attr_accessor :id
      attr_accessor :alias
      attr_accessor :api_key
      attr_accessor :user_id
      attr_accessor :created_at
      attr_accessor :updated_at
      attr_accessor :unspoken_words
      attr_accessor :signed_sentences
      attr_accessor :mathematica_uuid
      attr_accessor :player_mutex

      UPDATE_PARAMS = [
        :status,
        :active_legend_id,
        :api_key
      ]

      def initialize(jsonData = {})
        self.status = "playing"
        self.active_legend_id = 1
        self.id = 1
        self.alias = :memory_player
        self.api_key = :memory_api_key
        self.user_id = 1
        self.created_at = jsonData["created_at"] || Time.now
        self.updated_at = jsonData["updated_at"] || Time.now
        self.unspoken_words = []
        self.signed_sentences = []
        self.mathematica_uuid = nil
        self.player_mutex = Mutex.new
      end

      def serialize!
        {
          id: self.id,
          unspoken_words: self.unspoken_words,
          signed_sentences: self.signed_sentences,
          mathematica_uuid: self.mathematica_uuid
        }
      end

      def current_language
        Aromancer::Memory::Dictionary.instance.words[self.mathematica_uuid]
      end

      def update(params)
        params = params[:player]
        if !params.kind_of?(Hash) || params.keys.any?{|k|
            !Aromancer::Memory::Player::UPDATE_PARAMS.include?(k.to_sym)
          }

          raise "invalid update params #{params}"
        end

        params.each{|k, v| self.send("#{k}=", v)}

        return json
      end

      def json(convert = true)
        @score = nil
        r = {
          "status": self.status,
          "active_legend_id": self.active_legend_id,
          "id": self.id,
          "alias": "#{self.alias}#{!self.current_language.nil? ? "(#{self.current_language.value_display})" : ""}",
          "api_key": self.api_key,
          "user_id": self.user_id,
          "created_at": self.created_at,
          "updated_at": self.updated_at,
          "score": self.current_score,
          "sentences": self.signed_sentences.map{|sentence_uuid|
            Aromancer::Memory::Dictionary.instance.sentences[sentence_uuid].json_sentence
          },
          "words": self.unspoken_words.map{|word_uuid|
            w = Aromancer::Memory::Dictionary.instance.words[word_uuid]
            raise "invalid word_uuid!" if w.nil?
            w
          }.sort_by{|w|
            [w.value, w.suit.to_s]
          }.map{|w|
            w.json_word
          }
        }
        convert ? r.to_json : r
      end

      def current_score
        # todo: implement score
        return @score unless @score.nil?
        @score = self.signed_sentences.map{|sentence_uuid|
          Aromancer::Memory::Dictionary.instance.sentences[sentence_uuid].weight
        }.sum
        @score
      end

      # expects word to be the "signature word" if sign = true
      def submit_turn(
        word,
        sentence_id = nil,
        words = [],
        sign = false,
        is_stack = false,
        entry: nil
      )
        is_playing_turn = false
        sentence = nil
        # entry = active_legend.current.entries.find_by(id: entry&.id) || active_legend.current.entries.create(
        #   player: self,
        #   word: word,
        #   description: "#{self.alias}_submit_turn_#{word.value_display}."
        # )
        # player is adding their own word to the scroll
        is_playing_turn = self.unspoken_words.include?(word.uuid) || words.any?{|w| self.unspoken_words.include?(w.uuid)}

        if words.any?
          # entry_desc = ""
          sentence = Aromancer::Memory::Dictionary.instance.sentences[sentence_id]
          if sentence.nil?
            sentence = Aromancer::Memory::Dictionary.instance.create_sentence!(
              self.id, # author_id
              sign ? word.uuid : nil, # signature_word_uuid
              is_stack, # is_stack
              word.value, # value
              current_language # mathematica
            )
            # entry_desc = "#{self.alias}_created_sentence_==>>_"
          else
            # entry_desc = "#{self.alias}_modified_sentence:#{sentence.value_display}_==>>_"
            if sign
              sentence.signature_word_uuid = word.uuid
              # entry_desc = "#{self.alias}_signed_sentence_==>>_"
            end
            sentence.author_id = self.id
            sentence.is_stack = is_stack
            unless current_language.nil?
              sentence.mathematica_uuid = current_language.uuid
              sentence.language = Aromancer::Memory::Word.language_for_mathematica(current_language)
            end
          end

          # sentence should always exist here
          sentence.word_uuids = words.map{|w| w.uuid}.uniq

          wids_to_remove = sentence.word_uuids
          wids_to_remove << word.uuid
          wids_to_remove << current_language.uuid unless current_language.nil?

          # remove all words from scroll_words
          wids_to_remove.each{|word_uuid|
            if Aromancer::Memory::Scroll.instance.spoken_words.include?(word_uuid)
              Aromancer::Memory::Scroll.instance.spoken_words.delete(word_uuid)
            end
          }
        end # if words.any?

        if is_playing_turn
          Aromancer::Memory::Dictionary.instance.writables = {}
          # if no sentence, add word to scroll
          Aromancer::Prompt.say("#{self.class.name} submitting #{word}")
          Aromancer::Memory::Scroll.submit_turn(word, sentence)
        elsif !sentence.nil?
          Aromancer::Memory::Scroll.process_sentence(sentence)
        end
        Aromancer::Storage.instance.clear_cache!
      end
    end
  end
end