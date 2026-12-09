# frozen_string_literal: true

=begin

  memory.rb

  aromancer memory module.

  by i2097i

=end

module Aromancer
  module Memory

    def self.rules
      File.read(
        File.join(Reiquire::GEM_PATH, "lib/memory/word.rb")
      ).split(
        :"def weight".to_s
      )[1].split(
        :end.to_s
      )[0]
    end

  end
end
