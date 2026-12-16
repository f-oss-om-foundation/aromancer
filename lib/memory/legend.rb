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

      attr_reader :status
      attr_reader :created_at
      attr_reader :updated_at
      attr_reader :dealer
      attr_reader :turn_player
      attr_reader :winner
      attr_reader :state_mutex
      attr_reader :write_state_callback

      def self.initialize_with_data(serialized_data, write_state_callback)
        begin
          Aromancer::Cli.instance.set_is_login!
          self.instance.continue!(serialized_data, write_state_callback)
        rescue StandardError => e
          raise e
        end
      end

      def initialize
        @status = "created"
        @created_at = Time.now
        @updated_at = self.created_at
        @state_mutex = Mutex.new
        @dealer = self.players.first
        @turn_player = self.players.first
        @winner = nil
      end

      def continue!(initialize_data, write_state_callback)
        return start! unless initialize_data.kind_of?(Hash) &&
          !initialize_data.empty?

        @write_state_callback = write_state_callback
        self.state_mutex.synchronize do
          [
            :status,
            :dealer_id,
            :turn_player_id,
            :dictionary,
            :scroll,
            :players,
            :updated_at,
            :created_at
          ].each{|k|
            raise "missing initialize_data key! #{k}" unless initialize_data.keys.include?(k.to_s)
            key_data = initialize_data[k.to_s]

            case k
            when :dictionary
              Aromancer::Memory::Dictionary.instance.load(key_data)
            when :scroll
              Aromancer::Memory::Scroll.instance.load(key_data)
            when :players
              players = key_data
              raise "invalid player count! #{players}" unless players.kind_of?(Array) && players.count == 2
              players.each{|player_data|
                Aromancer::Memory::Player.deserialized_instance!(player_data)
              }
            when :status
              @status = key_data
            when :dealer_id
              if key_data.to_i == 1
                @dealer = Aromancer::Memory::Player.instance
              else
                @dealer = Aromancer::Memory::Bot.instance
              end
            when :turn_player_id
              if key_data.to_i == 1
                @turn_player = Aromancer::Memory::Player.instance
              else
                @turn_player = Aromancer::Memory::Bot.instance
              end
            when :updated_at, :created_at
              # todo: parse time
              # noop
            else
              self.send("#{k}=", initialize_data[k.to_s])
            end
          }
        end

        if self.turn_player == Aromancer::Memory::Bot.instance
          Aromancer::Memory::Bot.instance.submit_turn!
        end
      end

      def start!
        self.state_mutex.synchronize do
          @status = "started"
          Aromancer::Memory::Scroll.instance.add_record("#{self.class.name} #{self.status}")

          @dealer = ((Time.now.to_i * SecureRandom.rand(3..7)) % 2 == 0 ? self.players.first : self.players.second)
          dealer_record_text = I18n.t("serverless.dealer_random", alias: self.dealer.alias)
          Aromancer::Prompt.say(dealer_record_text)
          Aromancer::Memory::Scroll.instance.add_record(dealer_record_text)
          if self.dealer == Aromancer::Memory::Player.instance
            @turn_player = Aromancer::Memory::Bot.instance
          else
            @turn_player = Aromancer::Memory::Player.instance
          end
          turn_player_record_text = I18n.t("serverless.turn_player", alias: self.turn_player.alias)
          Aromancer::Prompt.say(turn_player_record_text)
          Aromancer::Memory::Scroll.instance.add_record(turn_player_record_text)
        end

        if self.turn_player == Aromancer::Memory::Bot.instance
          Aromancer::Memory::Bot.instance.submit_turn!
        else
          raise "invalid call to '#{__method__}'! not in serverless mode!" unless Aromancer::Cli.instance.is_serverless
          cut_index = nil
          valid_values = [
            "v > 0",
            "v < 84"
          ].join(", ")
          while Aromancer::Memory::Dictionary.instance.cut_index.nil?
            begin
              cut_index = Aromancer::Prompt.p.ask("submit cut_index to begin (#{valid_values}): ")
              Aromancer::Memory::Dictionary.submit_cut_index!(cut_index&.to_i)
            rescue StandardError => e
              Aromancer::Prompt.say("#{cut_index} is not a valid cut index. must be (#{valid_values}) #{e.message}")
              cut_index = nil
            end
          end
          self.dequeue_words!
        end
        Aromancer::Storage.instance.clear_cache!
        Aromancer::Api.load_arena
        Thread.main[:route] = :legend_menu
      end

      def complete!
        self.state_mutex.synchronize do
          sweepable_words = Aromancer::Memory::Scroll.instance.spoken_words.map{|word_uuid|
            Aromancer::Memory::Dictionary.instance.words[word_uuid]
          }
          sweepable_sentences = Aromancer::Memory::Scroll.instance.unsigned_sentences.map{|sentence_uuid|
            Aromancer::Memory::Dictionary.instance.sentences[sentence_uuid]
          }
          unless sweepable_words.empty? && sweepable_sentences.empty?
            last_signed_sentence = nil
            Aromancer::Memory::Scroll.instance.records.keys.sort.reverse.each{|record_timestamp_key|
              break unless last_signed_sentence.nil?
              Aromancer::Prompt.say("looking for last_signed_sentence...")
              r = Aromancer::Memory::Scroll.instance.records[record_timestamp_key]
              next unless r.word_uuids.any?
              Aromancer::Prompt.say("found record: #{r}")
              w = Aromancer::Memory::Dictionary.instance.words[r.word_uuids.first]
              w.flush!
              s = w.self_sentence
              Aromancer::Prompt.say("found sentence: #{s}")
              next if s.nil? || s.signature.nil?
              last_signed_sentence = s
            }
            raise "missing last_signed_sentence!" if last_signed_sentence.nil?
            scroll_sweeper = last_signed_sentence.author
            Aromancer::Memory::Scroll.instance.add_record("completing legend. scroll_sweeper is #{scroll_sweeper.alias}")
            # create new sentence with params
            sweeper_sentence = Aromancer::Memory::Dictionary.instance.create_sentence!(
              scroll_sweeper.id, # author_id
              sweepable_words.first&.uuid ||
                sweepable_sentences&.first&.word_uuids.first&.uuid, # signature_word_uuid
              false,
              0,
              nil
            )
            sweepable_words.each{|w| sweeper_sentence.word_uuids << w.uuid}
            sweepable_sentences.each{|s| s.word_uuids.each{|w| sweeper_sentence.word_uuids << w}}
            sweepable_sentences.each{|s|
              Aromancer::Memory::Scroll.instance.unsigned_sentences.delete(s.uuid)
              Aromancer::Memory::Dictionary.instance.sentences.delete(s.uuid)
            }
            Aromancer::Memory::Scroll.process_sentence(sweeper_sentence)
            Aromancer::Memory::Scroll.instance.add_record(
              "adding sweeper sentence to #{scroll_sweeper.alias}'s signed_sentences",
              sweeper_sentence.word_uuids
            )
          end
        end

        if Aromancer::Memory::Player.instance.current_score > Aromancer::Memory::Bot.instance.current_score
          @winner = Aromancer::Memory::Player.instance
        else
          @winner = Aromancer::Memory::Bot.instance
        end

        @status = "complete"
        Aromancer::Memory::Scroll.instance.add_record("#{self.class.name} #{self.status}")
        Thread.new{
          Aromancer::Memory::Legend.instance.serialize!
        }
      end

      def dequeue_words!
        self.state_mutex.synchronize do
          ordered_players = [
            self.turn_player,
            self.dealer
          ]

          raise "invalid call to #{__method__}!" unless ordered_players.all?{|player| player.unspoken_words.empty?}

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

      def set_turn_player!(player)
        raise "invalid player! #{player}" unless self.players.include?(player)
        @turn_player = player
      end

      def self.toggle_turn_player!
        Aromancer::Memory::Scroll.instance.add_record("#{self.name}.#{__method__}")
        self.instance.state_mutex.synchronize do
          self.instance.set_turn_player!(
            self.instance.turn_player == Aromancer::Memory::Bot.instance ? Aromancer::Memory::Player.instance : Aromancer::Memory::Bot.instance
          )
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
          status: self.status,
          dealer_id: self.dealer.id,
          turn_player_id: self.turn_player.id,
          dictionary: Aromancer::Memory::Dictionary.instance.serialize!,
          scroll: Aromancer::Memory::Scroll.instance.serialize!,
          players: self.players.map{|p| p.serialize!},
          updated_at: self.updated_at,
          created_at: self.created_at
        }
        if self.write_state_callback.nil?
          File.open(Aromancer::Storage.serverless_serialized_filepath, "w") do |f|
            f.write(serialized_data.to_json)
            f.flush
          end
        else
          self.write_state_callback.call(serialized_data)
        end
      end

      def players
        [
          Aromancer::Memory::Player.instance,
          Aromancer::Memory::Bot.instance
        ]
      end

      def to_s
        "#{Aromancer::UNICODE[:integral]}(:memory)#{Aromancer::UNICODE[:equals]}[#{self.players.map{|p| p.alias}.join(",")}](#{status})".gsub(" ", "_")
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
        return self.instance.final_state_json if self.instance.status == "complete"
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
          scroll_words: Aromancer::Memory::Dictionary.sorted!(
            Aromancer::Memory::Scroll.instance.spoken_words
          ).map{|w|
            w.json_word
          },
          sentences: Aromancer::Memory::Scroll.instance.unsigned_sentences.map{|sentence_uuid|
            Aromancer::Memory::Dictionary.instance.sentences[sentence_uuid].json_sentence
          },
        }.to_json
      end

      def final_state_json
        {
          title: self.status,
          players: self.players.map{|player| player.json(false)},
          winner: @winner&.alias,
          dealer: nil,
          turn_player: nil,
          scroll_words: [],
          sentences: []
        }.to_json
      end

      def self.get_stream(count = nil)
        count ||= Aromancer::Memory::Scroll.instance.records.keys.count
        keys = Aromancer::Memory::Scroll.instance.records.keys.last(count)

        {
          stream: keys.map{|k|
            Aromancer::Memory::Scroll.instance.records[k].to_s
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

        if writable_option.nil?
          writable.write!
        else
          writable_option.write!
        end

        Aromancer::Storage.instance.clear_cache!
        self.instance.state_mutex.synchronize do
          return self.get_arena
        end
      end

      def self.possibilities(selected_word_id)
        Aromancer::Memory::Dictionary.instance.words[selected_word_id].possibilities.to_json
      end

    end
  end
end
