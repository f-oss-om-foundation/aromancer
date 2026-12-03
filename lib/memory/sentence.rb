# frozen_string_literal: true

=begin

  memory/sentence.rb

  aromancer sentence.

  by i2097i

=end

module Aromancer
  module Memory
    class Sentence
      attr_reader :uuid
      attr_accessor :word_uuids
      attr_accessor :signature_word_uuid
      attr_accessor :mathematica_uuid
      attr_accessor :author_id
      attr_accessor :is_stack
      attr_accessor :value
      attr_accessor :language

      LANGUAGES = [
        :plus,
        :minus,
        :times,
        :over
      ]

      def initialize(author_id, signature_word_uuid, is_stack, value, mathematica)
        @uuid = FDot::Based.generate_uuid
        self.word_uuids = []
        self.signature_word_uuid = signature_word_uuid
        self.mathematica_uuid = mathematica&.uuid
        self.is_stack = is_stack
        self.language = Aromancer::Memory::Word.language_for_mathematica(mathematica)
        self.configure_value!
      end

      def signature
        Aromancer::Memory::Dictionary.instance.words[self.signature_word_uuid]
      end

      def mathematica
        Aromancer::Memory::Dictionary.instance.words[self.mathematica_uuid]
      end

      def words
        Aromancer::Memory::Dictionary.instance.words.values.select{|w| word_uuids.include?(w.uuid)}
      end

      def weight
        (signature&.weight || 0) + words.select{|w| w.uuid != self.signature_word_uuid}.map{|w| w.weight}.sum
      end

      def value_display
        "#{to_s}#{Aromancer::UNICODE[:equals]}#{value} <#{author.alias}>"
      end

      def author
        Aromancer::Memory::Legend.players.select{|p| p.id == self.author_id}.first
      end

      def to_s
        sig = !signature.nil? ? signature.value_display + "(SIG)_" : ""
        wds = words.map{|w| w.value_display}.join("_")
        stk = is_stack ? "_(STK)" : ""
        mth = "#{!mathematica.nil? ? mathematica.value_display : "#{Aromancer::UNICODE[:integral]}(#{Aromancer::UNICODE[:OPERATORS][:plus]})"}"
        wt = ""
        "#{mth}#{Aromancer::UNICODE[:equals]}[#{sig}#{wds}]#{stk}#{wt}".gsub(" ", "_")
      end

      def json_sentence
        {
          id: self.uuid,
          value: value,
          value_display: value_display,
          author: !author.nil? ? author.json(false).except(:words) : nil,
          signature: !signature.nil? ? signature.json_word : nil,
          words: words.sort_by{|w| [w.value, w.suit]}.map{|w| w.json_word},
          is_stack: is_stack,
          style: words.first&.style || :number
        }
      end

      def configure_value!
        calc = value
        if !signature.nil? && value != signature.value
          calc = signature.value
        elsif signature.nil?
          vals = words.map(&:value)
          # todo: implement writables serverless
          if !is_stack
            writable_option = Aromancer::Memory::Scroll.current_writable_option
            if !writable_option.nil?
              # clean up
              calc = JSON.parse(writable_option.payload || "{}")["value"] || 0
            else
              calc = vals.sum
            end
          else
            calc = vals.max
          end
        end
        self.value = calc
      end
    end
  end
end
