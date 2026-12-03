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
      def initialize(jsonData = {})
        super(jsonData)

        self.id = 2
        self.alias = :memory_bot
        self.user_id = 2
      end

      def submit_turn!
        Thread.new{
          Aromancer::Prompt.say("todo: bot submit turn")
          begin
            Aromancer::Memory::Bot.instance.submit_turn(
              Aromancer::Memory::Dictionary.instance.words[self.unspoken_words.first]
            )
          rescue StandardError => e
            Aromancer::Prompt.say("rescued in bot submit_turn!")
            raise e
          end
        }

        # return unless active_legend.present?||
        #   active_legend.started? ||
        #   active_legend.current&.turn_player.id == self.id


        # # todo:
        # # check if any sentences can be combined
        # option = get_best_option
        # handled = false
        # if ![true, false].include?(option) && option.present?
        #   writable_option = WritableOption.find_by(uuid: option[:uuid])

        #   if writable_option.present?
        #     writable_option.write!
        #     handled = true
        #   end
        # end

        # unless handled || option == true
        #   submit_turn(active_legend.current.player_words.where(player: self).sample.word)
        # end
      end

    end
  end
end
