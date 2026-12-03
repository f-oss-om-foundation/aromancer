# frozen_string_literal: true

=begin

  memory/writable_option.rb

  aromancer word writable_option.

  by i2097i

=end

module Aromancer
  module Memory
    class WritableOption

      attr_reader :uuid
      attr_accessor :payload

      def initialize(payload)
        @uuid = FDot::Based.generate_uuid
        self.payload = payload
      end

      def write!
        # writable_option payload example:

        # body: json
        # http_verb: http_verb,
        # value: numeric

        parsed = JSON.parse(payload).symbolize_keys
        body = (parsed[:body] || {}).symbolize_keys
        Aromancer::Memory::Scroll.instance.current_writable_option = self
        Aromancer::Prompt.say("writing writable option: #{body}")
        if parsed[:http_verb] == :put.to_s
          raise "not implemented! #{self.class.name}.#{__method__}"

          Aromancer::Memory::Arena.process_arena_update(
            body,
            Aromancer::Memory::Legend.instance.turn_player
            #, entry_text: parsed[:entry_text].strip.gsub(" ", "_")
          )
        else
          Aromancer::Memory::Arena.process_arena_create(
            body,
            Aromancer::Memory::Legend.instance.turn_player
            #, entry_text: parsed[:entry_text].strip.gsub(" ", "_")
          )
        end
        Aromancer::Memory::Scroll.instance.current_writable_option = nil
      end

    end
  end
end
