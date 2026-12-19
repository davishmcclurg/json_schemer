# frozen_string_literal: true
module JSONSchemer
  class EcmaRegexp
    class Syntax < Regexp::Syntax::Base
      # regexp_parser >= 2.3.0 uses syntax classes directly instead of instances
      # simplecov:disable
      SYNTAX = respond_to?(:implements) ? self : new
      # simplecov:enable
      SYNTAX.implements :anchor, Anchor::Extended
      SYNTAX.implements :assertion, Assertion::All
      # literal %i[number] to support regexp_parser < 2.2.0 (Backreference::Plain)
      SYNTAX.implements :backref, %i[number] + Backreference::Name
      # :meta_sequence, :bell, and :escape are not supported in ecma
      SYNTAX.implements :escape, Escape::Basic + (Escape::Control - %i[meta_sequence]) + (Escape::ASCII - %i[bell escape]) + Escape::Unicode + Escape::Meta + Escape::Hex + Escape::Octal
      SYNTAX.implements :property, UnicodeProperty::All
      SYNTAX.implements :nonproperty, UnicodeProperty::All
      # :comment is not supported in ecma
      SYNTAX.implements :free_space, (FreeSpace::All - %i[comment])
      SYNTAX.implements :group, Group::Basic + Group::Named + Group::Passive
      SYNTAX.implements :literal, Literal::All
      SYNTAX.implements :meta, Meta::Extended
      SYNTAX.implements :quantifier, Quantifier::Greedy + Quantifier::Reluctant + Quantifier::Interval + Quantifier::IntervalReluctant
      SYNTAX.implements :set, CharacterSet::Basic
      SYNTAX.implements :type, CharacterType::Extended
    end

    RUBY_EQUIVALENTS = {
      :anchor => {
        :bol => '\A',
        :eol => '\z'
      },
      :meta => {
        # https://262.ecma-international.org/5.1/#sec-15.10.2.8
        # https://262.ecma-international.org/5.1/#sec-7.3
        :dot => '[^\n\r\u2028\u2029]'
      },
      :type => {
        # https://262.ecma-international.org/5.1/#sec-15.10.2.12
        # https://262.ecma-international.org/5.1/#sec-7.2
        # https://262.ecma-international.org/5.1/#sec-7.3
        :space => '[\t\r\n\f\v\uFEFF\u2028\u2029\p{Zs}]',
        :nonspace => '[^\t\r\n\f\v\uFEFF\u2028\u2029\p{Zs}]'
      }
    }.freeze

    HEX_ESCAPES = %i[hex utf8_hex].freeze

    class << self
      def ruby_equivalent(pattern)
        Regexp::Scanner.scan(pattern).map do |type, token, text|
          Syntax::SYNTAX.check!(*Syntax::SYNTAX.normalize(type, token))
          if type == :escape && HEX_ESCAPES.include?(token)
            # ruby reads \x80-\xFF as utf-8 bytes; ecma reads each \xHH as a code point
            text.gsub(/\\x(\h{1,2})/) { format('\\u%04X', $1.hex) }
          else
            RUBY_EQUIVALENTS.dig(type, token) || text
          end
        rescue Regexp::Syntax::NotImplementedError
          raise InvalidEcmaRegexp, "invalid token #{text.inspect} (#{type}:#{token}) in #{pattern.inspect}"
        end.join
      rescue Regexp::Scanner::ScannerError
        raise InvalidEcmaRegexp, "invalid pattern #{pattern.inspect}"
      end
    end
  end
end
