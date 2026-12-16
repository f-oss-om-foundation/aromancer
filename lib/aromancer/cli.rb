# frozen_string_literal: true

=begin

  cli.rb

  aromancer cli

  by i2097i

=end

module Aromancer
  # instance runs on main thread
  class Cli
    include Singleton

    attr_accessor :error_timeout
    attr_accessor :last_render
    attr_accessor :should_clear_cache
    attr_reader :storage_mutex
    attr_accessor :ui_busy, :ui_thread
    attr_accessor :ws_busy, :ws_thread
    attr_accessor :running_dimension
    attr_accessor :is_serverless
    attr_reader :is_login

    RENDER_DELAY = 0.1

    def initialize
      @storage_mutex = Mutex.new
      self.should_clear_cache = false
      self.last_render = 0
      self.error_timeout = Time.now.to_i
      self.is_serverless = false
      @is_login = false

      Thread.main[:route] = :authentication
      Thread.main[:menu_runners] = {}
      Thread.main[:menu_options] = {}
    end

    def self.safe_exit!
      Aromancer::Storage.set_last_error(nil)
      if self.instance.running_dimension == :plugin_mode
        raise "plugin_mode"
      else
        exit
      end
    end

    def set_is_login!
      @is_login = true
    end

    def self.run_serverless(dimension = :default)
      self.instance.is_serverless = true
      self.run(dimension)
    end

    # user entry point
    def self.run(dimension = :default)
      if (self.instance.is_serverless && !self.instance.is_login) || (
        !self.instance.is_serverless &&
        Aromancer::Storage.instance.get_key(:server_url_host) == :memory.to_s
      )

        # purge serverless data
        # if is_serverless or not running serverless and still configured for serverless
        Aromancer::Prompt.say("purging serverless data")
        FileUtils.rm_rf(Aromancer::Storage.storage_filepath)
        Aromancer::Storage.instance.reload!
        Aromancer::Storage.storage_filepath
      end
      self.instance.running_dimension = dimension
      Aromancer::Websocket.instance
      Aromancer::Storage.instance.ensure_default_preferences_exist

      # load player on-start
      Aromancer::Api.set_active_legend_id(
        ({} || Aromancer::Storage.get_player)[:active_legend_id.to_s]
      ) unless Aromancer::Storage.get_player.nil?

      Aromancer::Prompt.say(I18n.t("shared.welcome", version: Aromancer::VERSION))

      self.instance.start_ui_thread # serverless runs here
      self.instance.start_ws_thread

      loop do
        begin

          if self.instance.should_clear_cache
            Aromancer::Storage.instance.clear_cache!
            self.instance.should_clear_cache = false
          end

          self.instance.ui_thread.join

        rescue NoMethodError => e
          Aromancer::Storage.set_last_error({
            status: -1,
            headers: e.to_s,
            body: e.message
          })
          if Aromancer::Storage.get_preference(:debug)
            Aromancer::Prompt.say(I18n.t("shared.last_error"))
            Aromancer::Prompt.say("sleeping 1 on main thread...")
            sleep(1)
          end
          Aromancer::Storage.instance.clear_cache!
          self.instance.start_ui_thread
          self.instance.start_ws_thread
          sleep(1)
          if self.instance.is_serverless
            Aromancer::Api.set_active_legend_id(nil)
            Thread.main[:route] = :authentication
          end
        rescue Interrupt => e
          Aromancer::Prompt.say("interrupt on main thread...exiting immediately.")
          return Aromancer::Cli.safe_exit!
        end
      end
    end

    def start_ui_thread(force = false)
      return if (@ui_busy || Time.now - @last_render < 2.0) && !force

      @ui_busy = true
      self.ui_thread&.exit
      self.ui_thread&.kill
      Thread.main[:menu_runners] = {}
      Thread.main[:menu_options] = {}
      Aromancer::Prompt.instance.reload!
      if self.is_serverless
        self.run_aromancer_game_loop
      else
        self.ui_thread = Thread.new do
          self.run_aromancer_game_loop
        end
      end
    end

    def start_ws_thread
      return if @ws_busy
      @ws_busy = true
      self.ws_thread&.exit
      self.ws_thread&.kill
      self.ws_thread = Thread.new do
        Aromancer::Websocket.instance.disconnect
        loop do
          player = Aromancer::Storage.get_player
          if player.nil? ||
            player["active_legend_id"].nil?
            @ws_busy = true
            Aromancer::Websocket.instance.disconnect
          elsif !player["api_key"].nil? &&
            !player["active_legend_id"].nil? &&
            (Aromancer::Websocket.instance.socket.nil? || Aromancer::Websocket.instance.socket.closed?)
            # attempt websocket connection
            @ws_busy = true
            Aromancer::Websocket.instance.connect
            if Aromancer::Storage.get_arena.nil?
              Aromancer::Api.load_arena
              sleep(Aromancer::Cli::RENDER_DELAY)
              Aromancer::Cli.instance.start_ui_thread(true)
            end
          end
          @ws_busy = false
          sleep(Aromancer::Cli::RENDER_DELAY)
        end
      end
    end

    private

    def run_aromancer_game_loop
      loop do
        menu_options = Thread.main[:menu_options][Thread.main[:route]]
        menu_runners = Thread.main[:menu_runners][Thread.main[:route]]
        unless menu_options.nil? ||
          menu_runners.nil? ||
          menu_options.empty? ||
          menu_runners.empty?

          Aromancer::Routes.resume
          sleep(Aromancer::Cli::RENDER_DELAY)
          Aromancer.print_hud

          v = Aromancer::Prompt.p.select("", menu_options, show_help: :always, cycle: true, per_page: 11)
          runners = menu_runners.select{|r| r[:value] == v}
          runners = menu_runners.select{|r| r[:value].nil?} if runners.empty?

          if runners.any?
            r = runners.first
            r[:proc].call(v)
          end

        else
          sleep(Aromancer::Cli::RENDER_DELAY)
          Aromancer::Routes.resume
          # Aromancer.print_hud
        end
        self.ui_busy = false
        self.last_render = Time.now
        sleep(Aromancer::Cli::RENDER_DELAY)
      end
    end

  end
end
