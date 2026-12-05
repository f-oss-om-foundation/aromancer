# frozen_string_literal: true

=begin

  memory/arena.rb

  aromancer memory arena.

  by i2097i

=end

module Aromancer
  module Memory
    module Arena

      # Arena::CREATE_PAYLOAD
      CREATE_PAYLOAD = {
        arena: {
          word_id: "integer, this is the 'word being played' this turn",
          sentence_id: "integer, this is the 'sentence being played' this turn (optional)",
          sentence: {
            signature_id: "integer, null-able, if present, attempt to sign the sentence.",
            word_ids: "integer array, word ids to include in sentence.",
            is_stack: "boolean, is_stack for new sentence.",
          }
        }
      }

      # Arena::UPDATE_PAYLOAD
      UPDATE_PAYLOAD = {
        arena: {
          sentence_ids: "integer array, sentence ids to combine",
          value: "integer, value of the new sentence.",
          is_stack: "boolean, is_stack for new sentence."
        }
      }

      # this is used for combining sentences into one
      # it does not count as the player's turn so long
      # as they are holding a valid signature word.
      def self.process_arena_update(arena, player)

        Aromancer::Prompt.less("#{__method__}\narena: #{arena}\nplayer:#{player}")
        if arena.nil?
          # missing params
          error_message = "missing arena param"
          # {code: 400, name: :bad_request}
          respond_with_error :bad_request, error_message
          return
        end

        sentence_ids = arena["sentence_ids"]
        if !sentence_ids.kind_of?(Array) ||
          sentence_ids.count <= 1
          # need at least 2 valid open sentences to continue
          error_message = "invalid :sentence_ids configuration: #{sentence_ids}"
          # {code: 400, name: :bad_request}
          respond_with_error :bad_request, error_message
          return
        end

        to_combine = []
        sentence_ids.each{|sentence_uuid|
          to_combine << Aromancer::Memory::Dictionary.instance.sentences[sentence_uuid]
        }

        if to_combine.count != sentence_ids.count
          error_message = "missing open sentences for sentence ids: #{sentence_ids}."
          # {code: 400, name: :bad_request}
          respond_with_error :bad_request, error_message
          return
        end

        sigs = Aromancer::Memory::Dictionary.instance.words.select{|k, v|
          player.unspoken_words.include?(k) && v.value == arena["value"].to_i
        }
        if sigs.empty?
          # player must be able to sign the resultant sentence
          error_message = "player cannot sign the new sentence of value #{arena["value"]}."
          # {code: 400, name: :bad_request}
          respond_with_error :bad_request, error_message
          return
        end

        # get all word ids from sentence_ids
        word_ids = to_combine.map{|s| s.word_uuids}.flatten.uniq
        words = Aromancer::Memory::Dictionary.instance.words.values.select{|w|
          word_ids.include?(w.uuid)
        }
        if words.count != word_ids.count
          Aromancer::Prompt.less("words.count: #{words.count}\nword_ids.count: #{word_ids.count}\nto_combine: #{to_combine}")
          error_message = "unexpected sentence word ids: #{word_ids}."
          # {code: 400, name: :bad_request}
          respond_with_error :bad_request, error_message
          return
        end

        # create new sentence with params
        sentence = Aromancer::Memory::Dictionary.instance.create_sentence!(
          player.id, # author_id
          nil, # signature_word_uuid
          arena["is_stack"], # is_stack
          arena["value"].to_i, # value
          to_combine.select{|s| !s.mathematica.nil?}.flatten.first&.mathematica
        )

        if sentence.nil?
          error_message = "error creating new sentence: #{sentence}."
          # {code: 400, name: :bad_request}
          respond_with_error :bad_request, error_message
          return
        end

        # delete sentence_ids
        sentence_ids.each{|sentence_uuid|
          Aromancer::Memory::Dictionary.instance.sentences.delete(sentence_uuid)
          Aromancer::Memory::Scroll.instance.unsigned_sentences.delete(sentence_uuid)
        }

        # attach all of the words
        words.each{|w|
          sentence.word_uuids << w.uuid unless sentence.word_uuids.include?(w.uuid)
        }

        sentence.after_update!
        Aromancer::Memory::Dictionary.instance.sentences[sentence.uuid] = sentence
        Aromancer::Storage.instance.clear_cache!

        # chapter.entries.create(
        #   player: player,
        #   action: :edit_sentence,
        #   description: arena["wytyd"]
        # )
      end

      def self.respond_with_error(code, name)
        Aromancer::Prompt.say(name)
        Aromancer::Prompt.say("#{self.name}.#{__method__}")
        Aromancer::Prompt.say(code)
        Aromancer::Prompt.say(name)
        raise "#{code}! #{name}"
      end

      def self.process_arena_create(arena, player)
        if arena.nil?
          # missing params
          error_message = "missing arena param"
          # {code: 400, name: :bad_request}
          respond_with_error :bad_request, error_message
        end

        word = nil
        if !arena["word_id"].nil?
          if player.unspoken_words.include?(arena["word_id"])
            word = Aromancer::Memory::Dictionary.instance.words[arena["word_id"]]
          end

          if word&.mathematica?
            player.submit_turn(word.uuid)
            return
          end
        end

        if word.nil? &&
          Aromancer::Memory::Scroll.instance.spoken_words.include?(arena["word_id"])

          word = Aromancer::Memory::Dictionary.instance.words[arena["word_id"]]
        end

        existing_sentence = nil
        if word.nil?
          existing_sentence = Aromancer::Memory::Dictionary.instance.sentences[arena["sentence_id"]]
          unless existing_sentence.nil? && arena["value"].nil?
            existing_sentence.value = arena["value"].to_s
          end
        end

        if word.nil? && existing_sentence.nil?
          error_message = "invalid value(s) at param [word_id or sentence_id]"
          # {code: 400, name: :bad_request}
          respond_with_error :bad_request, error_message
        end

        sws = []
        sentence = nil
        promise = nil
        should_sign = false
        is_stack = false
        if !arena["sentence"].nil?
          sentence = arena["sentence"]
          word_ids = sentence["word_ids"] || existing_sentence&.word_uuids

          should_sign = !sentence["signature_id"].nil?

          is_stack = sentence["is_stack"]
          if !word_ids.nil? &&
            word_ids.kind_of?(Array) &&
            word_ids.any?

            # ensure all payload sentence scroll words are
            # in the current story's dictionary words.
            sws = Aromancer::Memory::Dictionary.instance.words.values.select{|word|
              word_ids.include?(word.uuid)
            }
            # if sws.count != word_ids.count
            #   error_message = "sentence words array is present but contains invalid word ids(s)"
            #   # {code: 400, name: :bad_request}
            #   respond_with_error :bad_request, error_message, word_ids
            #   return
            # end
          end
        end

        if word.nil?
          if should_sign
            word = Aromancer::Memory::Dictionary.instance.words[sentence["signature_id"]]
          else
            # expect the player's word to be in the payload sentence words
            word = sws.select{|w| player.unspoken_words.include?(w.uuid)}.first
            if word.nil?
              word = sws.select{|w| Aromancer::Memory::Scroll.instance.spoken_words.include?(w.uuid)}.first
            end

            if word.nil?
              error_message = "unable to find word when modifying a sentence"
              # {code: 400, name: :bad_request}
              respond_with_error :bad_request, error_message
              return
            end
          end
        end

        # if we make it here, the payload is ready to be submitted
        # @new_entry = chapter.entries.create(
        #   player: player,
        #   word: word,
        #   description: entry_text
        # )

        Aromancer::Prompt.say("word: #{word}")
        Aromancer::Prompt.say("existing_sentence: #{existing_sentence}")
        Aromancer::Prompt.say("sws: #{sws}")
        Aromancer::Prompt.say("should_sign: #{should_sign}")
        Aromancer::Prompt.say("is_stack: #{is_stack}")

        player.submit_turn(
          word,
          existing_sentence&.uuid,
          sws,
          should_sign,
          is_stack
          # entry: @new_entry
        )
      end
    end

  end
end
