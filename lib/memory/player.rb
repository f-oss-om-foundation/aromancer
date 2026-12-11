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
      attr_reader :id
      attr_reader :alias
      attr_reader :api_key
      attr_reader :user_id
      attr_reader :created_at
      attr_reader :updated_at
      attr_reader :unspoken_words
      attr_reader :signed_sentences
      attr_accessor :mathematica_uuid
      attr_reader :player_mutex

      UPDATE_PARAMS = [
        :status,
        :active_legend_id
      ]

      def initialize
        self.status = "playing"
        self.active_legend_id = 1
        @id = 1
        @alias = :memory_player
        @api_key = :memory_api_key
        @user_id = 1
        @created_at = Time.now
        @updated_at = Time.now
        @unspoken_words = []
        @signed_sentences = []
        self.mathematica_uuid = nil
        @player_mutex = Mutex.new
      end

      def serialize!
        result = {}
        self.class.serialize_keys.map{|k| result[k] = self.send(k)}
        result
      end

      def self.serialize_keys
        [
          :id,
          :unspoken_words,
          :signed_sentences,
          :mathematica_uuid
        ]
      end

      def self.deserialized_instance!(initialize_data)
        raise "invalid initialize_data! #{initialize_data}" unless initialize_data.kind_of?(Hash) &&
          self.valid_initialize_data?(initialize_data)

        player_instance = Aromancer::Memory::Player.instance
        if initialize_data["id"] != 1
          player_instance = Aromancer::Memory::Bot.instance
        end
        player_instance.load(initialize_data)
      end

      def load(initialize_data)
        @created_at = initialize_data["created_at"] || Time.now
        @updated_at = initialize_data["updated_at"] || Time.now
        @unspoken_words = initialize_data["unspoken_words"] || []
        @signed_sentences = initialize_data["signed_sentences"] || []
        self.mathematica_uuid = initialize_data["mathematica_uuid"] || nil
      end

      def self.valid_initialize_data?(initialize_data)
        self.serialize_keys.all?{|k|
          case k
          when :id
            return [1, 2].include?(initialize_data[k.to_s])
          when :unspoken_words, :signed_sentences
            return initialize_data[k.to_s].kind_of?(Array)
          else
            return true
          end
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
        record_text = ""
      )
        is_playing_turn = false
        sentence = nil

        # player is adding their own word to the scroll
        is_playing_turn = self.unspoken_words.include?(word.uuid) || words.any?{|w| self.unspoken_words.include?(w.uuid)}

        if words.any?
          record_text = ""
          sentence = Aromancer::Memory::Dictionary.instance.sentences[sentence_id]
          if sentence.nil?
            sentence = Aromancer::Memory::Dictionary.instance.create_sentence!(
              self.id, # author_id
              sign ? word.uuid : nil, # signature_word_uuid
              is_stack, # is_stack
              word.value, # value
              current_language # mathematica
            )
            record_text = "#{self.alias}_created_sentence_==>>_"
          else
            record_text = "#{self.alias}_modified_sentence:#{sentence.value_display}_==>>_"
            if sign
              sentence.signature_word_uuid = word.uuid
              record_text = "#{self.alias}_signed_sentence_==>>_"
            end
            sentence.author_id = self.id
            sentence.is_stack = is_stack
            unless current_language.nil?
              sentence.mathematica_uuid = current_language.uuid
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
          Aromancer::Memory::Dictionary.instance.clear_writables!
          # if no sentence, add word to scroll
          Aromancer::Prompt.say("#{self.class.name} submitting #{word}")
          Aromancer::Memory::Scroll.submit_turn(word, sentence)
          Aromancer::Memory::Scroll.instance.add_record(
            "#{record_text}#{sentence.to_s}",
            sentence.word_uuids
          ) unless sentence.nil? && record_text.empty?
        elsif !sentence.nil?
          Aromancer::Memory::Scroll.process_sentence(sentence)
          Aromancer::Memory::Scroll.instance.add_record(
            "#{record_text}#{sentence.to_s}",
            sentence.word_uuids
          ) unless record_text.empty?
        end
        Aromancer::Storage.instance.clear_cache!
      end
    end
  end
end