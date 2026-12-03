# frozen_string_literal: true

=begin

  http.rb

  aromancer http interface.

  by i2097i

=end

module Aromancer
  class Http
    include Singleton

    HEADERS = { "Content-Type": "application/json" }

    def self.auth_header
      {"Authorization": "Bearer #{Aromancer::Storage.get_player["api_key"]}"}
    end

    def self.sign_in(email_address, password)
      if Aromancer::Cli.instance.is_serverless
        return Aromancer::Memory::Server.send(__method__, email_address, password)
      end

      begin
        Faraday.new(
          url: Aromancer::Storage.get_server_url,
          headers: HEADERS,
          params: {
            email_address: email_address,
            password: password
          }
        ).post("/session")
      rescue StandardError => e
        Aromancer::InternalStatus.generate_error(e)
      end
    end

    def self.sign_up(email_address, password, password_confirmation)
      if Aromancer::Cli.instance.is_serverless
        return Aromancer::Memory::Server.send(__method__, email_address, password, password_confirmation)
      end

      begin
        Faraday.new(
          url: Aromancer::Storage.get_server_url,
          headers: HEADERS,
          params: {
            user: {
              email_address: email_address,
              password: password,
              password_confirmation: password_confirmation
            }
          }
        ).post("/users")
      rescue StandardError => e
        Aromancer::InternalStatus.generate_error(e)
      end
    end

    def self.sign_out
      if Aromancer::Cli.instance.is_serverless
        return Aromancer::Memory::Server.send(__method__)
      end

      begin
        Faraday.new(
          url: Aromancer::Storage.get_server_url,
          headers: HEADERS.merge(auth_header),
        ).delete("/session")
      rescue StandardError => e
        Aromancer::InternalStatus.generate_error(e)
      end
    end

    def self.create_legend(params)
      if Aromancer::Cli.instance.is_serverless
        return Aromancer::Memory::Server.send(__method__, params)
      end
      begin
        Faraday.new(
          url: Aromancer::Storage.get_server_url,
          headers: HEADERS.merge(auth_header),
          params: params
        ).post("/legends")
      rescue StandardError => e
        Aromancer::InternalStatus.generate_error(e)
      end
    end

    def self.get_legends
      if Aromancer::Cli.instance.is_serverless
        return Aromancer::Memory::Server.send(__method__)
      end

      begin
        Faraday.new(
          url: Aromancer::Storage.get_server_url,
          headers: HEADERS.merge(auth_header),
        ).get("/legends")
      rescue StandardError => e
        Aromancer::InternalStatus.generate_error(e)
      end
    end

    def self.find_legends
      if Aromancer::Cli.instance.is_serverless
        return Aromancer::Memory::Server.send(__method__)
      end

      begin
        Faraday.new(
          url: Aromancer::Storage.get_server_url,
          headers: HEADERS.merge(auth_header),
        ).get("/legends/find")
      rescue StandardError => e
        Aromancer::InternalStatus.generate_error(e)
      end
    end

    def self.update_player(params)
      if Aromancer::Cli.instance.is_serverless
        return Aromancer::Memory::Server.send(__method__, params)
      end

      begin
        Faraday.new(
          url: Aromancer::Storage.get_server_url,
          headers: HEADERS.merge(auth_header),
          params: params
        ).put("/players/#{Aromancer::Storage.get_player["id"]}")
      rescue StandardError => e
        Aromancer::InternalStatus.generate_error(e)
      end
    end

    def self.get_arena
      if Aromancer::Cli.instance.is_serverless
        return Aromancer::Memory::Server.send(__method__)
      end

      legend_id = (Aromancer::Storage.get_player || {})["active_legend_id"]
      return Aromancer::InternalStatus.generate_error(StandardError.new("#{__method__}: no active legend")) if legend_id.nil?

      begin
        Faraday.new(
          url: Aromancer::Storage.get_server_url,
          headers: HEADERS.merge(auth_header),
        ).get("/legends/#{legend_id}/arena")
      rescue StandardError => e
        Aromancer::InternalStatus.generate_error(e)
      end
    end

    def self.get_stream(count = nil)
      if Aromancer::Cli.instance.is_serverless
        return Aromancer::Memory::Server.send(__method__, count)
      end

      legend_id = (Aromancer::Storage.get_player || {})["active_legend_id"]
      return Aromancer::InternalStatus.generate_error(StandardError.new("#{__method__}: no active legend")) if legend_id.nil?

      count_param = count.nil? || count.to_i <= 0 ? "" : "?last_count=#{count}"
      begin
        Faraday.new(
          url: Aromancer::Storage.get_server_url,
          headers: HEADERS.merge(auth_header),
        ).get("/legends/#{legend_id}/stream#{count_param}")
      rescue StandardError => e
        Aromancer::InternalStatus.generate_error(e)
      end
    end

    def self.get_word_possibilities(selected_word_id)
      if Aromancer::Cli.instance.is_serverless
        return Aromancer::Memory::Server.send(__method__, selected_word_id)
      end

      legend_id = (Aromancer::Storage.get_player || {})["active_legend_id"]
      return Aromancer::InternalStatus.generate_error(StandardError.new("#{__method__}: no active legend")) if legend_id.nil?

      begin
        Faraday.new(
          url: Aromancer::Storage.get_server_url,
          headers: HEADERS.merge(auth_header),
        ).get("/legends/#{legend_id}/words/#{selected_word_id}/possibilities")
      rescue StandardError => e
        Aromancer::InternalStatus.generate_error(e)
      end
    end

    def self.submit_turn(request_uuid, params = {})
      if Aromancer::Cli.instance.is_serverless
        return Aromancer::Memory::Server.send(__method__, request_uuid, params.to_json)
      end

      legend_id = (Aromancer::Storage.get_player || {})["active_legend_id"]
      return Aromancer::InternalStatus.generate_error(StandardError.new("#{__method__}: no active legend")) if legend_id.nil?

      begin
        Faraday.new(
          url: Aromancer::Storage.get_server_url,
          headers: HEADERS.merge(auth_header),
          params: params
        ).put("/legends/#{legend_id}/arena/#{request_uuid}")
      rescue StandardError => e
        Aromancer::InternalStatus.generate_error(e)
      end
    end

    def self.load_rules
      if Aromancer::Cli.instance.is_serverless
        return Aromancer::Memory::Server.send(__method__)
      end

      begin
        Faraday.new(
          url: Aromancer::Storage.get_server_url,
          headers: HEADERS.merge(auth_header),
        ).get("/")
      rescue StandardError => e
        Aromancer::InternalStatus.generate_error(e)
      end
    end
  end
end
