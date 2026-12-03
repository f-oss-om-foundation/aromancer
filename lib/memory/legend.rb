# frozen_string_literal: true

=begin

  memory/legend.rb

  aromancer memory legend.

  by i2097i

=end

module Aromancer
  module Memory
    class Legend
      include Singleton

      attr_accessor :status
      attr_accessor :created_at
      attr_accessor :updated_at
      attr_accessor :dealer
      attr_accessor :turn_player

      def initialize
        self.status = "started"
        self.created_at = Time.now
        self.updated_at = self.created_at

        self.dealer = (self.created_at.to_i % 2 == 0 ? self.class.players.first : self.class.players.second)
        Aromancer::Prompt.say(I18n.t("serverless.dealer_random", alias: self.dealer.alias))
        if self.dealer == Aromancer::Memory::Player.instance
          self.turn_player = Aromancer::Memory::Bot.instance
        else
          self.turn_player = Aromancer::Memory::Player.instance
        end
        Aromancer::Prompt.say(I18n.t("serverless.turn_player", alias: self.turn_player.alias))

        self.dequeue_words!

        if self.turn_player == Aromancer::Memory::Bot.instance
          Aromancer::Memory::Bot.instance.submit_turn!
        end
      end

      def complete!
        raise "todo: implement #{self.class.name}.#{__method__}"
      end

      def dequeue_words!
        ordered_players = [
          self.turn_player,
          self.dealer
        ]
        11.times do
          break if Aromancer::Memory::Dictionary.instance.ordered_queue.empty?
          ordered_players.each{|player|
            Aromancer::Memory::Dictionary.instance.deal_one_word(player)
          }
        end
      end

      def self.toggle_turn_player!
        if self.instance.turn_player == Aromancer::Memory::Bot.instance
          self.instance.turn_player = Aromancer::Memory::Player.instance
        else
          self.instance.turn_player = Aromancer::Memory::Bot.instance
        end

        if self.players.all?{|player| player.unspoken_words.empty?}
          if Aromancer::Memory::Dictionary.instance.ordered_queue.empty?
            # todo: not implemented yet
            self.instance.complete!
            return
          else
            # dequeue if needed
            self.instance.dequeue_words!
          end
        end

        if self.instance.turn_player == Aromancer::Memory::Bot.instance
          Aromancer::Memory::Bot.instance.submit_turn!
        else
          Aromancer::Storage.instance.clear_cache!
          Aromancer::Api.load_arena
          Thread.main[:route] = :legend_menu
        end
      end

      def self.players
        [
          Aromancer::Memory::Player.instance,
          Aromancer::Memory::Bot.instance
        ]
      end

      def to_s
        "#{Aromancer::UNICODE[:integral]}(:memory)#{Aromancer::UNICODE[:equals]}[#{self.class.players.map{|p| p.alias}.join(",")}](#{status})".gsub(" ", "_")
      end

      def json(convert = true)

        r = {
          "status": self.status,
          "id": 1,
          "value_display": self.to_s,
          "story_count": 1,
          "player_count": 1,
          "created_at": self.created_at,
          "updated_at": self.updated_at
        }
        convert ? r.to_json : r
      end

      def self.get_legends
        [self.instance.json(false)].to_json
      end

      def self.find_legends
        self.get_legends
      end

      def self.get_arena
        {
          title: Aromancer::Memory::Dictionary.current_title,
          players: self.players.map{|p| {id: p.id, alias: p.alias}},
          dealer: self.instance.dealer.json(false),
          turn_player: self.instance.turn_player.json(false),
          player: Aromancer::Memory::Player.instance.json(false),
          bot_player: Aromancer::Memory::Bot.instance.json(false),
          scroll_words: Aromancer::Memory::Scroll.instance.spoken_words.map{|word_uuid|
            Aromancer::Memory::Dictionary.instance.words[word_uuid]
          }.sort_by{|w|
            [w.value, w.suit]
          }.map{|w|
            w.json_word
          },
          sentences: Aromancer::Memory::Scroll.instance.unsigned_sentences.map{|sentence_uuid|
            Aromancer::Memory::Dictionary.instance.sentences[sentence_uuid].json_sentence
          },
        }.to_json
      end

      def self.get_stream(count)
        {stream: []}.to_json
      end

      def self.submit_turn(writable_uuid, params)
        writable = Aromancer::Memory::Dictionary.instance.writables[writable_uuid]
        raise "missing writable! #{writable_uuid}" if writable.nil?
        writable_option = nil
        if params.kind_of?(Hash) &&
          !params["option_uuid"].nil? &&
          !writable.writable_options[params["option_uuid"]].nil?

          writable_option = writable.writable_options[params["option_uuid"]]
        end

        if writable_option.nil?
          writable.write!
        else
          writable_option.write!
        end

        Aromancer::Storage.instance.clear_cache!
        self.get_arena
      end

      def self.possibilities(selected_word_id)
        Aromancer::Memory::Dictionary.instance.words[selected_word_id].possibilities.to_json
      end

    end
  end
end