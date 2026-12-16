# frozen_string_literal: true

=begin

  memory/word.rb

  aromancer word modified for serverless.

  by i2097i

=end
module Aromancer
  module Memory
    class Word

      attr_reader :uuid
      attr_accessor :order_index
      attr_reader :style
      attr_reader :suit
      attr_reader :value
      attr_accessor :is_drawn

      STYLES = [
        :number,
        :page,
        :knight,
        :queen,
        :king,
        # :"_\u002b_".to_sym,
        # :"_\u002d_".to_sym,
        # :"_\u00d7_".to_sym,
        # :"_\u00f7_".to_sym
      ]

      SUITS = [
        :trumps,
        :cups,
        :swords,
        :pentacles,
        :wands,
        :mathematica
      ]

      def initialize(order_index, suit, value, style = :number, override_uuid: nil)
        @uuid = override_uuid || FDot::Based.generate_uuid
        self.order_index = order_index.to_i
        @suit = suit.to_sym
        @value = value.to_i
        @style = style.to_sym
        self.is_drawn = false
      end

      def serialize!
        {
          uuid: self.uuid,
          order_index: self.order_index,
          style: self.style,
          suit: self.suit,
          value: self.value,
          is_drawn: self.is_drawn
        }
      end

      def flush!
        @value_display = nil
        @self_sentence = nil
      end

      def self.style_for_language(language)
        :"_#{Aromancer::UNICODE[:OPERATORS][language].to_sym}_".to_s
      end

      def to_s
        "the #{self.number? ? self.value : self.style} of #{self.suit}."
      end

      def number?
        @is_number ||= self.style == Aromancer::Memory::Word::STYLES[0]
      end

      def trumps?
        @is_trumps ||= self.suit == Aromancer::Memory::Word::SUITS[0]
      end

      def cups?
        @is_cups ||= self.suit == Aromancer::Memory::Word::SUITS[1]
      end

      def swords?
        @is_swords ||= self.suit == Aromancer::Memory::Word::SUITS[2]
      end

      def pentacles?
        @is_pentacles ||= self.suit == Aromancer::Memory::Word::SUITS[3]
      end

      def wands?
        @is_wands ||= self.suit == Aromancer::Memory::Word::SUITS[4]
      end

      def mathematica?
        @is_mathematica ||= self.suit == Aromancer::Memory::Word::SUITS[5]
      end

      def value_display
        return @value_display unless @value_display.nil?
        @value_display = "#{Aromancer::UNICODE[:integral]}(#{self.class.style_for_language(self.style).to_s.gsub("_", "")})" if self.mathematica?
        @value_display = "#{self.suit.to_s.split("")[0].upcase}(#{self.number? ? self.value : self.style[0..1].upcase})" if @value_display.nil?
        @value_display
      end

      def json_word
        {
          id: uuid,
          value_display: value_display,
          suit_display: suit.upcase,
          value: value,
          suit: suit,
          style: style,
          humanized: to_s
        }
      end

      def weight
        return @weight unless @weight.nil?
        # aromancer rules:

        # => each story has a total possible of 11 points.
        # => addition is the default language.
        # => mathematica words change the player's language for their next sentence.

        # !todo: not fully implemented in code yet!
        #
        #
        # => if player has >= 1 authored, unsigned sentence(s) on the scroll,
        # => they can only:
        #   => place word on the scroll
        #   => sign anything else
        #   => create/stack sentences that equal value of authored, unsigned sentence(s)
        #   => modify authored, unsigned sentence to equal value of any other player word
        #
        #
        # !todo: not fully implemented in code yet!

        # scoring:

        # 1 => most words
        # 1 => most trumps
        # 1 => most face words
        # 1 => most swords (masculine)
        # 1 => most wands (masculine)
        # 1 => ten of cups (feminine)
        # 1 => ten of pentacles (feminine)
        # 4 => aces (1 each)

        # the following code is where the score is calculated:

        # mathematica words get zero weight
        return 0 if mathematica?
        # self is a non-mathematica word
        wt = (1.0 / 78.0) if true == true
        # self is a trumps word
        wt += (1.0 / 22.0) if self.trumps?
        # self is a face word
        wt += (1.0 / 16.0) unless self.number? || self.trumps?
        # self is a 10 of cups or pentacles
        wt +=  1.0 if (self.cups? || self.pentacles?) && self.value == 10
        # self is a swords or wands
        wt += (1.0 / 14.0) if (self.swords? || self.wands?)
        # self is an ace
        wt +=  1.0 if self.value == 1 && self.number? && !self.trumps?

        # return total weight
        wt
        @weight = wt

        @weight
      end

      def player_word?
        player_words.include?(self)
      end

      def player
        Aromancer::Memory::Legend.instance.turn_player
      end

      def player_words
        return [] if player.nil?
        Aromancer::Memory::Dictionary.instance.words.values.select{|w| player.unspoken_words.include?(w.uuid)}
      end

      def numeric_player_words
        player_words.filter{|w| w.uuid != self.uuid && w.number?}
      end

      def scroll_words
        Aromancer::Memory::Dictionary.instance.words.values.select{|w|
          Aromancer::Memory::Scroll.instance.spoken_words.include?(w.uuid)
        }
      end

      def scroll_sentences
        Aromancer::Memory::Dictionary.instance.sentences.values.select{|s|
          Aromancer::Memory::Scroll.instance.unsigned_sentences.include?(s.uuid)
        }
      end

      def self_sentence
        @self_sentence ||= Aromancer::Memory::Dictionary.instance.sentences.values.select{|v| v.word_uuids.include?(self.uuid)}.first
      end

      # if self is used in a sentence,
      # return self_sentence.value else return self.value
      def absolute_value
        return self_sentence.value unless self_sentence.nil?

        self.value
      end

      def self.language_for_mathematica(mathematica)
        return :plus if mathematica.nil? || !mathematica.mathematica?
        Aromancer::UNICODE[:OPERATORS][mathematica.style]
      end

      def possibilities
        @for_type = nil
        return {
          word: self.json_word,
          for_type: possibility_for_type,
          options: []
        } if player.nil?
        @self_sentence = nil
        writable = Aromancer::Memory::Writable.new(self.uuid)
        Aromancer::Memory::Dictionary.instance.writables[writable.uuid] = writable
        mapper = Proc.new{|action, o|
          http_verb = :post
          humanized_title = "#{!self_sentence.nil? ? self_sentence.value_display : value_display}#{!player.current_language.nil? ? " #{player.current_language.value_display}" : ""} #{action}"
          total_weight = 0

          payload = {}
          s = nil
          if o.kind_of?(Sentence)
            s = o
          end
          w = o if s.nil?

          result_value = 0
          case action
          when :can_sign
            if s.nil?
              if self_sentence.nil?
                # create new sentence & sign with self
                result_value = self.absolute_value
                humanized_title += " a new sentence with #{w.value_display}"
                total_weight = self.weight + w.weight
                payload = {
                  word_id: self.uuid,
                  sentence: {
                    signature_id: self.uuid,
                    word_ids: [w.uuid]
                  }
                }
              else
                # sign self_sentence with w
                result_value = w.absolute_value
                humanized_title += " a new sentence with #{w.value_display}"
                total_weight = self_sentence.weight + w.weight
                payload = {
                  sentence_id: self_sentence.uuid,
                  sentence: {
                    signature_id: w.uuid
                  }
                }
              end
            else
              result_value = self.absolute_value
              humanized_title += " #{s.value_display}"
              total_weight = self.weight + s.weight
              payload = {
                sentence_id: s.uuid,
                sentence: {
                  signature_id: self.uuid
                }
              }
            end
          when :can_combine
            if s.nil?
              if self_sentence.nil?
                # combine self with w
                result_value = self.combined_with_value(w)
                humanized_title += " with #{w.value_display} = #{result_value}"
                total_weight = self.weight + w.weight
                payload = {
                  word_id: possibility_for_type == :player_word ? self.uuid : w.uuid,
                  sentence: {
                    word_ids: [self.uuid, w.uuid]
                  }
                }
              else
                # add w to self_sentence
                result_value = self.combined_with_value(w)
                humanized_title += " with #{w.value_display} = #{result_value}"
                total_weight = self_sentence.weight + w.weight
                payload = {
                  sentence_id: self_sentence.uuid,
                  sentence: {
                    word_ids: self_sentence.word_uuids + [w.uuid]
                  }
                }
              end
            else
              if self_sentence.nil?
                # add self to s
                result_value = self.combined_with_value(s.words.first)
                humanized_title += " with #{s.value_display} = #{result_value}"
                total_weight = s.weight + self.weight
                payload = {
                  sentence_id: s.uuid,
                  value: result_value,
                  sentence: {
                    word_ids: s.word_uuids + [self.uuid]
                  }
                }
              else
                # merge self_sentence & s
                result_value = self.combined_with_value(s.words.first)
                humanized_title += " with #{s.value_display} = #{result_value}"
                total_weight = self_sentence.weight + s.weight
                http_verb = :put
                payload = {
                  sentence_ids: [self_sentence.uuid, s.uuid],
                  value: result_value
                }
              end
            end
          when :can_stack
            result_value = self.absolute_value
            if s.nil?
              if self_sentence.nil?
                # stack self with w
                humanized_title += " with #{w.value_display}"
                total_weight = self.weight + w.weight
                payload = {
                  word_id: self.uuid,
                  sentence: {
                    word_ids: [self.uuid, w.uuid],
                    value: result_value,
                    is_stack: true
                  }
                }
              else
                # add w to self_sentence
                humanized_title += " with #{w.value_display}"
                total_weight = self_sentence.weight + w.weight
                payload = {
                  sentence_id: self_sentence.uuid,
                  sentence: {
                    word_ids: self_sentence.word_uuids + [w.uuid],
                    value: result_value,
                    is_stack: true
                  }
                }
              end
            else
              if self_sentence.nil?
                # add self to s
                humanized_title += " with #{s.value_display}"
                total_weight = self.weight + s.weight
                payload = {
                  sentence_id: s.uuid,
                  sentence: {
                    word_ids: s.word_uuids + [self.uuid],
                    value: result_value,
                    is_stack: true
                  }
                }
              else
                # merge self_sentence & s
                humanized_title += " with #{s.value_display}"
                total_weight = self_sentence.weight + s.weight
                http_verb = :put
                payload = {
                  sentence_ids: [self_sentence.uuid, s.uuid],
                  value: result_value,
                  is_stack: true
                }
              end
            end
          end

          option = writable.create_writable_option({
            body: payload,
            http_verb: http_verb,
            entry_text: humanized_title.gsub("", "_"),
            value: result_value
          }.to_json)

          {
            uuid: option.uuid,
            action: action,
            word: w&.json_word,
            sentence: s&.json_sentence,
            humanized_title: humanized_title,
            total_weight: total_weight.round(4),
            result_value: result_value
          }
        }

        result = []
        result += (can_sign_options || []).map{|o| mapper.call(:can_sign, o)}
        result += (can_combine_options || []).map{|o| mapper.call(:can_combine, o)}
        result += (can_stack_options || []).map{|o| mapper.call(:can_stack, o)}

        {
          uuid: writable.uuid,
          word: self.json_word,
          for_type: possibility_for_type,
          options: result.sort_by{|o| o[:total_weight]}.reverse
        }
      end

      private

        def possibility_for_type
          return @for_type unless @for_type.nil?

          # self is a player word
          for_type = :player_word if player_words.include?(self)
          # self is a scroll word
          for_type = :scroll_word if !for_type &&
            scroll_words.include?(self)
          # self is a scroll sentence
          for_type = :scroll_sentence if !for_type &&
            !self_sentence.nil? &&
            Aromancer::Memory::Scroll.instance.unsigned_sentences.include?(self_sentence.uuid)

          @for_type = for_type
          @for_type
        end

        def signature_matcher(words)
          words.select{|w|
            (number? && w.number? && self.absolute_value == w.absolute_value) || # numbers
            (self.style == w.style && !number? && !w.number? && !mathematica? && !w.mathematica?) # face words
          }
        end

        def can_sign_options
          return [] if mathematica?

          case possibility_for_type
          when :player_word
            #
            # => get all scroll words and sentences that equal self.value
            #
            #     can_sign =
            #       self.value == scroll_word.value || self.value == scroll_sentence.value
            #
            return signature_matcher(scroll_words) +
              scroll_sentences.select{|ss|
                self.absolute_value == ss.value
              }

          when :scroll_word, :scroll_sentence
            # when :scroll_word
            #
            # => get all player words that equal self.value
            #
            #     can_sign =
            #       self.value == player_word.value
            #
            #

            # when :scroll_sentence
            #
            # => all player words that equal self.sentence.value
            #
            #     can_sign =
            #       self.sentence.value == player_word.value
            #
            return [] if !self_sentence.nil? && self_sentence.is_stack
            return signature_matcher(player_words)
          end
        end

        def can_combine_options
          return [] unless number?
          player_aus = Aromancer::Memory::Dictionary.instance.sentences.values.select{|s|
            s.uuid != self_sentence&.uuid
            s.author_id == player.id &&
            s.signature.nil?
          }

          case possibility_for_type
          when :player_word
            #
            # => all scroll words and sentences that sum to value of any other player word.
            #
            #     can_combine =
            #       self.value + scroll_word.value == any_player_word.value ||
            #       self.value + sentence.value == any_player_word.value
            #
            #
            #   note: only do this if self's style is number. no combining face cards right now
            #
            #
            return scroll_words.select{|w|
              w.number? && numeric_player_words.any?{|pw|
                pw.value == combined_with_value(w) &&
                (!player_aus.any? || player_aus.first.value == pw.value)
              }
            } + scroll_sentences.select{|ss|
              !ss.is_stack && numeric_player_words.any?{|pw|
                pw.number? && pw.value == combined_with_value(ss.words.first)
              }
            }
          when :scroll_word
            #
            # => all player/scroll words and sentences that sum to == value of other player word.
            #
            #     can_combine =
            #       self.value + player_word.value == any_player_word.value ||
            #       self.value + scroll_word.value == any_player_word.value ||
            #       self.value + unsigned_sentences.value == any_player_word.value ||
            #
            #
            return player_words.select{|w|
              w.number? && numeric_player_words.any?{|pw|
                pw.value == combined_with_value(w) &&
                (!player_aus.any? || player_aus.first.value == pw.value)
              }
            } + scroll_words.select{|w|
              w.uuid != self.uuid && w.number? && numeric_player_words.any?{|pw|
                pw.value == combined_with_value(w) &&
                (!player_aus.any? || player_aus.first.value == pw.value)
              }
            } + scroll_sentences.select{|ss|
              !ss.is_stack && numeric_player_words.any?{|pw|
                pw.value == combined_with_value(ss.words.first) &&
                (!player_aus.any? || player_aus.first.value == pw.value)
              }
            }
          when :scroll_sentence
            # => all player/scroll words and sentences that sum to == value of other player word.
            #
            #     can_combine =
            #       self.sentence.value + player_word.value == any_player_word.value ||
            #       self.sentence.value + scroll_word.value == any_player_word.value ||
            #       self.sentence.value + unsigned_sentences.value == any_player_word.value
            #
            #
            return [] if !self_sentence.nil? && self_sentence.is_stack
            return player_words.select{|w|
              w.number? && numeric_player_words.any?{|pw|
                pw.value == combined_with_value(w) &&
                (!player_aus.any? || player_aus.first.value == pw.value)
              }
            } + scroll_words.select{|w|
              w.number? && numeric_player_words.any?{|pw|
                pw.value == combined_with_value(w) &&
                (!player_aus.any? || player_aus.first.value == pw.value)
              }
            } + scroll_sentences.select{|ss|
              (self_sentence.nil? || self_sentence.uuid != ss.uuid) &&
              numeric_player_words.any?{|pw|
                pw.value == combined_with_value(ss.words.first) &&
                (!player_aus.any? || player_aus.first.value == pw.value)
              }
            }
          end
        end

        def can_stack_options
          return [] unless number?

          case possibility_for_type
          when :player_word
            #
            # => all scroll/player words and sentences that can form a stack
            #
            #     can_stack = self.value == scroll_word.value && any_other_player_word.value == self.value ||
            #       self.value == sentence.value && any_other_player_word.value == self.value
            #
            return scroll_words.select{|w|
              w.number? && (
                self.absolute_value == w.value && numeric_player_words.select{|pw|
                  pw.value == w.value
                }.any?
              )
            } + scroll_sentences.select{|ss|
              self.absolute_value == ss.value && numeric_player_words.select{|pw|
                pw.value == ss.value
              }.any?
            }
          when :scroll_word, :scroll_sentence
            # when :scroll_word
            #
            # => all scroll/player words and sentences that can form a stack
            #
            #     can_stack = self.value == player_word.value && any_other_player_word.value == self.value ||
            #       self.value == scroll_word.value && any_other_player_word.value == self.value ||
            #       self.value == sentence.value && any_other_player_word.value == self.value
            #
            #
            # when :scroll_sentence
            #
            # => all scroll/player words and sentences that can form a stack
            #
            #     can_stack = self.sentence.value == player_word.value && any_other_player_word.value == self.sentence.value ||
            #       self.sentence.value == scroll_word.value && any_other_player_word.value == self.sentence.value ||
            #       self.sentence.value == sentence.value && any_other_player_word.value == self.sentence.value ||
            #
            #
            return player_words.select{|w|
              w.number? && (
                self.absolute_value == w.value && numeric_player_words.select{|pw|
                  w.uuid != pw.uuid && pw.value == w.value
                }.any?
              )
            } + scroll_words.select{|w|
              w.uuid != self.uuid && w.number? && (
                self.absolute_value == w.value && numeric_player_words.select{|pw|
                  pw.value == w.value
                }.any?
              )
            } + scroll_sentences.select{|ss|
              ((self_sentence.nil? && :scroll_sentence != possibility_for_type) || self_sentence.uuid != ss.uuid) &&
              self.absolute_value == ss.value && numeric_player_words.select{|pw|
                pw.value == ss.value
              }.any?
            }
          end
        end

        # force_language is used for mathematica calculations
        def combined_with_value(combined_with_word, force_language = nil)
          return 0 unless number? && combined_with_word.number?

          # if the player currently has a mathematica applied, use it
          force_language = player.current_language.style unless player.current_language.nil?
          language = force_language

          if language.nil?
            if !self_sentence.nil?
              # if self is a sentence word, apply rules from self_sentence language

              # cannot combine sentences if languages do not match
              return 0 if !combined_with_word.self_sentence.nil? &&
                self_sentence.language != combined_with_word.self_sentence.language

              # cannot combine
              return 0 if self_sentence.is_stack && combined_with_word.absolute_value != self.absolute_value

              language = (force_language || self_sentence.language || :plus).to_sym
            elsif !combined_with_word.self_sentence.nil?
              # if combined_with_word is a sentence word, apply rules from combined_with_word.self_sentence language

              # cannot combine
              return 0 if combined_with_word.self_sentence.is_stack && combined_with_word.absolute_value != self.absolute_value

              language = (force_language || combined_with_word.self_sentence.language || :plus).to_sym
            end
          end

          case language || :plus
          when :plus
            return self.absolute_value + combined_with_word.absolute_value
          when :minus
            return self.absolute_value - combined_with_word.absolute_value
          when :times
            return self.absolute_value * combined_with_word.absolute_value
          when :over
            return self.absolute_value.to_f / combined_with_word.absolute_value.to_f
          end
        end

    end
  end
end
