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
      attr_accessor :state_mutex

      def initialize
        self.status = "started"
        self.created_at = Time.now
        self.updated_at = self.created_at
        self.state_mutex = Mutex.new
        Aromancer::Memory::Scroll.instance.add_record("#{self.class.name} #{self.status}")

        self.state_mutex.synchronize do
          self.dealer = (self.created_at.to_i % 2 == 0 ? self.players.first : self.players.second)
          dealer_record_text = I18n.t("serverless.dealer_random", alias: self.dealer.alias)
          Aromancer::Prompt.say(dealer_record_text)
          Aromancer::Memory::Scroll.instance.add_record(dealer_record_text)
          if self.dealer == Aromancer::Memory::Player.instance
            self.turn_player = Aromancer::Memory::Bot.instance
          else
            self.turn_player = Aromancer::Memory::Player.instance
          end
          turn_player_record_text = I18n.t("serverless.turn_player", alias: self.turn_player.alias)
          Aromancer::Prompt.say(turn_player_record_text)
          Aromancer::Memory::Scroll.instance.add_record(turn_player_record_text)
        end
        self.dequeue_words!

        if self.turn_player == Aromancer::Memory::Bot.instance
          Aromancer::Memory::Bot.instance.submit_turn!
        end
      end

      def complete!
        raise "todo: implement #{self.class.name}.#{__method__}"
      end

      def dequeue_words!
        self.state_mutex.synchronize do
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
          Aromancer::Memory::Scroll.instance.add_record(
            "#{Aromancer::Memory::Dictionary.current_title}: #{self.class.name}.#{__method__}"
          )
        end
      end

      def self.toggle_turn_player!
        Aromancer::Memory::Scroll.instance.add_record("#{self.name}.#{__method__}")
        self.instance.state_mutex.synchronize do
          if self.instance.turn_player == Aromancer::Memory::Bot.instance
            self.instance.turn_player = Aromancer::Memory::Player.instance
          else
            self.instance.turn_player = Aromancer::Memory::Bot.instance
          end
        end
        Aromancer::Memory::Scroll.instance.add_record("set turn_player to #{self.instance.turn_player.alias}")
        if self.instance.players.all?{|player| player.unspoken_words.empty?}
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
          Thread.main[:route] = :legend_menu
        end
        Aromancer::Storage.instance.clear_cache!
        Aromancer::Api.load_arena

        Thread.new{
          Aromancer::Memory::Legend.instance.serialize!
        }
      end

      def serialize!
        serialized_data = {
          dealer_id: self.dealer.id,
          turn_player_id: self.turn_player.id,
          dictionary: Aromancer::Memory::Dictionary.instance.serialize!,
          scroll: Aromancer::Memory::Scroll.instance.serialize!,
          players: self.players.map{|p| p.serialize!}
        }
        File.open(Aromancer::Storage.serverless_serialized_filepath, "w") do |f|
          f.write(serialized_data.to_json)
          f.flush
        end
      end

      def players
        [
          Aromancer::Memory::Player.instance,
          Aromancer::Memory::Bot.instance
        ]
      end

      def to_s
        @value_display ||= "#{Aromancer::UNICODE[:integral]}(:memory)#{Aromancer::UNICODE[:equals]}[#{self.players.map{|p| p.alias}.join(",")}](#{status})".gsub(" ", "_")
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
        p = Aromancer::Memory::Player.instance.json(false)
        b = Aromancer::Memory::Bot.instance.json(false)
        d = self.instance.dealer.id == Aromancer::Memory::Player.instance.id ? p : b
        tp = self.instance.turn_player.id == Aromancer::Memory::Player.instance.id ? p : b
        {
          title: Aromancer::Memory::Dictionary.current_title,
          players: [p, b],
          dealer: d,
          turn_player: tp,
          player: p,
          bot_player: b,
          scroll_words: Aromancer::Memory::Scroll.instance.spoken_words.map{|word_uuid|
            Aromancer::Memory::Dictionary.instance.words[word_uuid]
          }.sort_by{|w|
            [w.value, w.suit.to_s]
          }.map{|w|
            w.json_word
          },
          sentences: Aromancer::Memory::Scroll.instance.unsigned_sentences.map{|sentence_uuid|
            Aromancer::Memory::Dictionary.instance.sentences[sentence_uuid].json_sentence
          },
        }.to_json
      end

      def self.get_stream(count = nil)
        count ||= Aromancer::Memory::Scroll.instance.records.keys.count
        keys = Aromancer::Memory::Scroll.instance.records.keys.last(count)

        {
          stream: keys.map{|k|
            "[#{k}]: #{Aromancer::Memory::Scroll.instance.records[k]}"
          }
        }.to_json
      end

      def self.submit_turn(writable_uuid, params)
        writable = nil
        writable_option = nil
        self.instance.state_mutex.synchronize do
          params = JSON.parse(params.to_json)
          writable = Aromancer::Memory::Dictionary.instance.writables[writable_uuid]

          raise "missing writable! #{writable_uuid}" if writable.nil?

          if params.kind_of?(Hash) &&
            !params["option_uuid"].nil? &&
            !writable.writable_options[params["option_uuid"]].nil?

            writable_option = writable.writable_options[params["option_uuid"]]
          end
        end

        # self.instance.turn_player.player_mutex.synchronize do
          if writable_option.nil?
            writable.write!
          else
            writable_option.write!
          end
        # end

        Aromancer::Storage.instance.clear_cache!
        self.instance.state_mutex.synchronize do
          return self.get_arena
        end
      end

      def self.possibilities(selected_word_id)
        # self.instance.state_mutex.synchronize do
          Aromancer::Memory::Dictionary.instance.words[selected_word_id].possibilities.to_json
        # end
      end

    end
  end
end