# frozen_string_literal: true

=begin

  internal_status.rb

  aromancer internal_status.

  by i2097i

=end

module Aromancer
  class InternalStatus
    attr_accessor :status, :body

    def initialize(status: -1, body: {})
      @status = status
      @body = body
    end

    def self.generate_created(body)
      self.new(
        status: 201,
        body: body
      )
    end

    def self.generate_success(body)
      self.new(
        status: 200,
        body: body
      )
    end

    def self.generate_error(e)
      self.new(
        status: -1,
        body: {error_message: e.message}.to_json
      )
    end
  end
end
