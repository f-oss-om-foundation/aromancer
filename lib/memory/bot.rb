# frozen_string_literal: true

=begin

  memory/player.rb

  aromancer memory player.

  by i2097i

=end

require_relative "./player"

module Aromancer
  module Memory
    class Bot < Aromancer::Memory::Player

      def initialize
        super

        @id = 2
        @alias = :memory_bot
        @user_id = 2
      end

      def submit_turn!
        return unless Aromancer::Memory::Legend.instance.turn_player.id == self.id
        return unless self.unspoken_words.any?
        unless Aromancer::Memory::Dictionary.instance.cut_index.kind_of?(Numeric)
          Aromancer::Memory::Dictionary.submit_cut_index!
          Aromancer::Memory::Legend.instance.dequeue_words! unless self.unspoken_words.any?
        end

        # todo:
        # check if any sentences can be combined
        option = get_best_option
        handled = false
        if ![true, false].include?(option) && !option.nil?
          writable_option = nil
          Aromancer::Memory::Dictionary.instance.writables.values.each{|writable|
            writable_option = writable.writable_options[option[:uuid]] if writable_option.nil?
          }

          if !writable_option.nil?
            writable_option.write!
            handled = true
          end
        end

        unless handled || option == true
          submit_turn(
            Aromancer::Memory::Dictionary.instance.words[self.unspoken_words.sample]
          )
        end
      end

      private

      def get_best_option
        words = self.unspoken_words.map{|word_uuid|
          Aromancer::Memory::Dictionary.instance.words[word_uuid]
        }

        return false unless words.any?

        # snapshot of bot's current language
        original_mathematica_uuid = self.mathematica_uuid

        # get best option from bot's player words
        option = max_weight_option(words)

        m_words = words.filter{|w| w.mathematica?}
        math_option = nil
        unless original_mathematica_uuid.nil? && (option.nil? || m_words.empty?)
          m_words.each{|m|
            self.mathematica_uuid = m.uuid
            math_option = max_weight_option(words)
            if !math_option.nil?
              if !option.nil? && math_option[:total_weight] < option[:total_weight]
                math_option = nil
              else
                math_option = m
              end
            end
          }
          self.mathematica_uuid = original_mathematica_uuid
        end

        if math_option.kind_of?(Aromancer::Memory::Word)
          submit_turn(math_option)
          return true
        end

        option
      end

      def max_weight_option(words)
        max = 0
        option = nil
        words.each{|w|
          poss = w.possibilities[:options].max{|o| o[:total_weight]}
          if !poss.nil? && max < poss[:total_weight]
            max = poss[:total_weight]
            option = poss
          end
        }
        option
      end

    end
  end
end
