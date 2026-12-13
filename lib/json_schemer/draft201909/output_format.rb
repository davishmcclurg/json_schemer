# frozen_string_literal: true
module JSONSchemer
  module Draft201909
    module OutputFormat
      module ToOutputUnit
        EMPTY_ARRAY = [].freeze

        def to_output_unit(result)
          super.merge!(
            'keywordLocation' => "##{Format.fragment_encode(result.resolved_keyword_location)}",
            'instanceLocation' => "##{Format.fragment_encode(result.resolved_instance_location)}",
            # `errors` or `annotation` is required in draft2019-09
            # it will be overwritten if there are actual errors
            result.nested_key => EMPTY_ARRAY
          )
        end
      end

      class Basic < Draft202012::OutputFormat::Basic
        extend ToOutputUnit
      end

      class Detailed < Draft202012::OutputFormat::Detailed
        extend ToOutputUnit
      end

      class Verbose < Draft202012::OutputFormat::Verbose
        extend ToOutputUnit
      end
    end
  end
end
