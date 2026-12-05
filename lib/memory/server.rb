# frozen_string_literal: true

=begin

  memory/server.rb

  aromancer memory server.

  by i2097i

=end

module Aromancer
  module Memory
    class Server
      include Singleton

      attr_accessor :in_game

      def initialize
        self.in_game = false
        Aromancer::Memory::Legend.instance
      end

      def self.connect_serverless_websockets
        self.instance.in_game = true
      end

      def self.sign_in(email_address, password)
        return Aromancer::InternalStatus.generate_created(Aromancer::Memory::Player.instance.json)
      end

      def self.sign_up(email_address, password, password_confirmation)
        return Aromancer::InternalStatus.generate_created(Aromancer::Memory::Player.instance.json)
      end

      def self.sign_out
        return Aromancer::InternalStatus.generate_success({})
      end

      def self.create_legend(params)
        return Aromancer::InternalStatus.generate_created(Aromancer::Memory::Legend.instance.json)
      end

      def self.get_legends
        Aromancer::InternalStatus.generate_success(Aromancer::Memory::Legend.get_legends)
      end

      def self.find_legends
        Aromancer::InternalStatus.generate_success(Aromancer::Memory::Legend.find_legends)
      end

      def self.update_player(params)
        return Aromancer::InternalStatus.generate_success(Aromancer::Memory::Player.instance.update(params))
      end

      def self.get_arena
        legend_id = (Aromancer::Storage.get_player || {})["active_legend_id"]
        if legend_id.nil?
          return Aromancer::InternalStatus.generate_error(StandardError.new("#{__method__}: no active legend"))
        end

        return Aromancer::InternalStatus.generate_success(Aromancer::Memory::Legend.get_arena)
      end

      def self.get_stream(count = nil)
        legend_id = (Aromancer::Storage.get_player || {})["active_legend_id"]
        return Aromancer::InternalStatus.generate_error(StandardError.new("#{__method__}: no active legend")) if legend_id.nil?

        count = count.nil? || count.to_i <= 0 ? nil : count
        return Aromancer::InternalStatus.generate_success(Aromancer::Memory::Legend.get_stream(count))
      end

      def self.get_word_possibilities(selected_word_id)
        legend_id = (Aromancer::Storage.get_player || {})["active_legend_id"]
        return Aromancer::InternalStatus.generate_error(StandardError.new("#{__method__}: no active legend")) if legend_id.nil?
        return Aromancer::InternalStatus.generate_success(Aromancer::Memory::Legend.possibilities(selected_word_id))
      end

      def self.submit_turn(request_uuid, params = {})
        legend_id = (Aromancer::Storage.get_player || {})["active_legend_id"]
        return Aromancer::InternalStatus.generate_error(StandardError.new("#{__method__}: no active legend")) if legend_id.nil?
        
        return Aromancer::InternalStatus.generate_success(Aromancer::Memory::Legend.submit_turn(request_uuid, params))
      end

      def self.load_rules
        return Aromancer::InternalStatus.generate_success({
          rules: Aromancer::Memory.rules
        }.to_json)
      end
    end
  end
end
