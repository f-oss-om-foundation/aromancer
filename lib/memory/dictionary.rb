# standard 78-card tarot deck with 6 mathematica operator words:
#
# 2-each of ["-", "×", "÷"]
#
# note: there are no "+" mathematica words because this
# is the default "language" of each sentence.
#
# total count in a dictionary is 84 words.
# one "story" is one full pass through the full tarot
# deck broken down by chapters.
#
# players are dealt the same number of words in each chapter.
#
# a standard 2-player story has 4 chapters
#
#   2 players x 11 words/each x 3 chapters = 66 words
#   2x11x3=(66) words each (3 chapters)
#
#   2 players x 9 words/each x 1 chapter = 18 words
#   2x9x1=(18) words each (last chapter)
#
# total: 84 = 66+18
#
module Aromancer
  module Memory
    class Dictionary
      include Singleton

      attr_reader :uuid
      attr_reader :words
      attr_reader :sentences
      attr_reader :writables
      attr_reader :ordered_queue

      def initialize
        @uuid = FDot::Based.generate_uuid
        @writables = {}
        self.generate
        Aromancer::Memory::Scroll.instance.add_record("#{self.class.name} initialization complete.")
      end

      def self.current_title
        case self.instance.ordered_queue.count
        when (84 - 22)
          return "chapter 1"
        when (84 - 44)
          return "chapter 2"
        when (84 - 66)
          return "chapter 3"
        when 0
          return "chapter 4"
        else
          return "not started"
        end
      end

      def serialize!
        {
          uuid: self.uuid,
          words: self.words.values.map{|w| w.serialize!},
          sentences: self.sentences.values.map{|s| s.serialize!},
          ordered_queue: self.ordered_queue,
          # writables: skipping these for now. regenerate on deserialization
        }
      end

      def self.serialize_keys
        [
          :uuid,
          :words,
          :sentences,
          :ordered_queue
        ]
      end

      def load(initialize_data)
        raise "invalid initialize_data! #{initialize_data}" unless initialize_data.kind_of?(Hash) &&
          self.class.valid_initialize_data?(initialize_data)

        @uuid = initialize_data["uuid"]
        @words = {}
        initialize_data["words"].each{|word_data|
          new_word_instance = Aromancer::Memory::Word.new(
            word_data["order_index"],
            word_data["suit"],
            word_data["value"],
            word_data["style"],
            override_uuid: word_data["uuid"]
          )
          @words[new_word_instance.uuid] = new_word_instance
        }
        initialize_data["sentences"].each{|sentence_data|
          self.create_sentence!(
            sentence_data["author_id"],
            sentence_data["signature_word_uuid"],
            sentence_data["is_stack"],
            sentence_data["value"],
            @words[sentence_data["mathematica_uuid"]],
            override_uuid: sentence_data["uuid"],
            word_uuids: sentence_data["word_uuids"]
          )
        }

        raise "invalid ordered_queue #{ordered_queue}" unless initialize_data["ordered_queue"].all?{|word_uuid|
          @words[word_uuid]&.kind_of?(Aromancer::Memory::Word)
        }
        @ordered_queue = initialize_data["ordered_queue"]
      end

      def self.valid_initialize_data?(initialize_data)
        self.serialize_keys.all?{|k|
          case k
          when :words
            return initialize_data[k.to_s].kind_of?(Array) &&
              initialize_data[k.to_s].count == self.instance.words.keys.count &&
              initialize_data[k.to_s].all?{|word_data|
                # ensure all words are present using existing words generated at initialize
                !self.instance.words.select{|wk, wv|
                  wv.value == word_data["value"] &&
                  wv.style == word_data["suit"]&.to_sym &&
                  wv.style == word_data["style"]&.to_sym
                }.first.nil?
              }
          else
            return true
          end
        }
      end

      def deal_one_word(player)
        word = get_top_word

        # last chapter in the story,
        # dictionary is empty.
        if word.nil?
          # todo: last chapter
          return
        end

        raise "invalid word!" unless self.words[word.uuid] == word
        player.unspoken_words << word.uuid
      end

      def get_top_word
        top = self.words[self.ordered_queue.pop]
        return nil if top.nil?

        top.is_drawn = true
        top
      end

      def clear_writables!
        @writables = {}
      end

      def create_sentence!(
        author_id,
        signature_word_uuid,
        is_stack,
        value,
        mathematica,
        override_uuid: nil,
        word_uuids: nil
      )
        new_sentence = Aromancer::Memory::Sentence.new(
          author_id,
          signature_word_uuid,
          is_stack,
          value,
          mathematica,
          override_uuid: override_uuid,
          word_uuids: word_uuids
        )
        self.sentences[new_sentence.uuid] = new_sentence

        new_sentence
      end

      private

      def generate
        @words = {}
        @sentences = {}
        @ordered_queue = []
        order_index_counter = 0
        Aromancer::Memory::Word::SUITS.each do |current_suit|
          total_words = 14
          case current_suit.to_sym
          when :trumps
            total_words = 22
            1..total_words.times do |i|
              new_word = Aromancer::Memory::Word.new(
                order_index_counter,
                current_suit,
                i == 0 ? total_words : i
              )
              self.words[new_word.uuid] = new_word
              order_index_counter += 1
            end
          when :mathematica # math operation cards that get applied to a sentence
            total_words = 6 # include 2-each of non-addition languages
            [
              # plus is the default for all game-play
              # :plus,
              :minus,
              :times,
              :over
            ].each do |language|
              2.times do
                new_word = Aromancer::Memory::Word.new(
                  order_index_counter,
                  current_suit,
                  0,
                  language
                )
                self.words[new_word.uuid] = new_word
                order_index_counter += 1
              end
            end
          else # minor arcana
            1..total_words.times do |i|
              i = i + 1
              s = nil
              v = nil
              new_word = nil
              case i
              when 11
                s = :page
                v = 0
              when 12
                s = :knight
                v = 0
              when 13
                s = :queen
                v = 0
              when 14
                s = :king
                v = 0
              end

              if v == 0 && !s.nil?
                # (order_index, suit, value, style = :number)
                new_word = Aromancer::Memory::Word.new(
                  order_index_counter,
                  current_suit,
                  v,
                  s
                )
              else
                new_word = Aromancer::Memory::Word.new(
                  order_index_counter,
                  current_suit,
                  i
                )
              end
              order_index_counter += 1
              self.words[new_word.uuid] = new_word
            end
          end
        end

        Aromancer::Prompt.say("running serverless")
        Aromancer::Prompt.say("#{self.class.name } listing dictionary words...")
        total_sum = 0.0
        self.words.values.sort_by{|w| w.order_index}.each{|w|
          word_weight = w.weight.to_s
          Aromancer::Prompt.say(
            "#{Aromancer::UNICODE[:integral]}(#{w.value_display})=[#{w}_#{Aromancer::UNICODE[:integral]}(#{Aromancer::UNICODE[:weight]})={#{word_weight}}_<#{w.uuid}>]",
            ljust: true
          )
          total_sum += w.weight
        }
        Aromancer::Prompt.say("total sum: #{total_sum.round.to_f}", rjust: true)

        Aromancer::Prompt.say("shuffling...")
        shuffled = words.values.map(&:order_index)
        SecureRandom.rand(22..SecureRandom.rand(33..44)).times do
          shuffled = shuffled.shuffle
        end
        @ordered_queue = shuffled.map{|order_index|
          word_instance = self.words.values.filter{|v| v.order_index == order_index}
          if word_instance.count > 1
            raise "invalid shuffle! #{shuffled} at #{order_index}. cannot have > 1 order_index per word! #{word_instance}"
          end
          word_instance = word_instance.first
          word_instance.uuid
        }
        raise "generate dictionary error! words.count not equal to 84?" unless words.keys.count == 84
        Aromancer::Prompt.say("starting aromancer serverless...")
      end
    end
  end
end
