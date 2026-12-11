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

      def initialize(author_id, signature_word_uuid, is_stack, value, mathematica, override_uuid: nil, word_uuids: nil)
        @uuid = override_uuid || FDot::Based.generate_uuid
        self.author_id = author_id
        self.word_uuids = word_uuids || []
        self.signature_word_uuid = signature_word_uuid
        self.mathematica_uuid = mathematica&.uuid
        self.is_stack = is_stack == true || is_stack == "true"
        self.configure_value!(value.to_i)
      end

      def language
        Aromancer::Memory::Dictionary.instance.words[self.mathematica_uuid]&.style&.to_sym
      end

      def serialize!
        {
          uuid: self.uuid,
          word_uuids: self.word_uuids,
          signature_word_uuid: self.signature_word_uuid,
          mathematica_uuid: self.mathematica_uuid,
          author_id: self.author_id,
          is_stack: self.is_stack,
          value: self.value
        }
      end


      def signature
        Aromancer::Memory::Dictionary.instance.words[self.signature_word_uuid]
      end

      def mathematica
        Aromancer::Memory::Dictionary.instance.words[self.mathematica_uuid]
      end

      def words
        @words ||= Aromancer::Memory::Dictionary.instance.words.values.select{|w| word_uuids.include?(w.uuid)}
      end

      def weight
        words.map{|w| w.weight}.sum
      end

      def value_display
        @value_display ||= "#{to_s}#{Aromancer::UNICODE[:equals]}#{value} <#{author.alias}>"
      end

      def author
        @author ||= Aromancer::Memory::Legend.instance.players.select{|p| p.id == self.author_id}.first
      end

      def after_update!
        @to_string_value = nil
        @author = nil
        @words = nil
        @value_display = nil
        self.word_uuids = self.word_uuids.uniq
        self.configure_value! unless is_stack && !self.value.nil?
      end

      def to_s
        return @to_string_value unless @to_string_value.nil?
        sig = !signature.nil? ? signature.value_display + "(SIG)_" : ""
        wds = word_uuids.select{|word_uuid|
          word_uuid != self.signature_word_uuid && word_uuid != self.mathematica_uuid
        }.map{|word_uuid| Aromancer::Memory::Dictionary.instance.words[word_uuid].value_display}.join("_")
        stk = is_stack ? "_(STK)" : ""
        mth = "#{!mathematica.nil? ? mathematica.value_display : "#{Aromancer::UNICODE[:integral]}(#{Aromancer::UNICODE[:OPERATORS][:plus]})"}"
        wt = ""
        @to_string_value = "#{mth}#{Aromancer::UNICODE[:equals]}[#{sig}#{wds}]#{stk}#{wt}".gsub(" ", "_")
        @to_string_value
      end

      def json_sentence
        {
          id: self.uuid,
          value: value,
          value_display: value_display,
          author: {
            id: author.id,
            alias: author.alias
          },
          signature: signature&.json_word || nil,
          words: words.sort_by{|w| [w.value, w.suit.to_s]}.map{|w| w.json_word},
          is_stack: is_stack,
          style: words.first&.style || :number
        }
      end

      def configure_value!(value_from_init = nil)
        calc = value
        if !signature.nil? && value != signature.value
          calc = signature.value
        elsif signature.nil?
          vals = words.map(&:value)
          # todo: implement writables serverless
          if !is_stack
            writable_option = Aromancer::Memory::Scroll.instance.current_writable_option
            if !writable_option.nil?
              # clean up
              calc = (JSON.parse(writable_option.payload || "{}")["value"] || 0).to_i
            else
              calc = value_from_init || vals.sum
            end
          else
            calc = value_from_init || vals.max
          end
        end
        self.value = calc
      end
    end
  end

end
