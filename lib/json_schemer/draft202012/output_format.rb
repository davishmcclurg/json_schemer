# frozen_string_literal: true
module JSONSchemer
  module Draft202012
    module OutputFormat
      class Classic < JSONSchemer::OutputFormat
        def self.output(result)
          Enumerator.new do |yielder|
            unless result.valid
              results = [result]
              while result = results.pop
                if result.ignore_nested || !result.nested&.any?
                  yielder << result.to_classic
                else
                  previous_results_size = results.size
                  result.nested.reverse_each do |nested_result|
                    results << nested_result if nested_result.valid == result.valid
                  end
                  yielder << result.to_classic if (results.size - previous_results_size) == 0
                end
              end
            end
          end
        end
      end

      class Flag < JSONSchemer::OutputFormat
        def self.output(result)
          { 'valid' => result.valid }
        end

        def self.short_circuit?
          true
        end
      end

      class Basic < JSONSchemer::OutputFormat
        def self.output(result)
          out = to_output_unit(result)
          if result.nested&.any?
            out[result.nested_key] = Enumerator.new do |yielder|
              results = [result]
              while current_result = results.pop
                if current_result.ignore_nested || !current_result.nested&.any?
                  yielder << to_output_unit(current_result)
                else
                  previous_results_size = results.size
                  current_result.nested.reverse_each do |nested_result|
                    results << nested_result if nested_result.valid == result.valid
                  end
                  yielder << to_output_unit(current_result) unless (results.size - previous_results_size) == 1
                end
              end
            end
          end
          out
        end
      end

      class Detailed < JSONSchemer::OutputFormat
        def self.output(result)
          return to_output_unit(result) if result.ignore_nested || !result.nested&.any?
          matching_results = result.nested.select { |nested_result| nested_result.valid == result.valid }
          if matching_results.size == 1
            output(matching_results.first)
          else
            out = to_output_unit(result)
            if matching_results.any?
              out[result.nested_key] = Enumerator.new do |yielder|
                matching_results.each { |nested_result| yielder << output(nested_result) }
              end
            end
            out
          end
        end
      end

      class Verbose < JSONSchemer::OutputFormat
        def self.output(result)
          out = to_output_unit(result)
          if result.nested&.any?
            out[result.nested_key] = Enumerator.new do |yielder|
              result.nested.each { |nested_result| yielder << output(nested_result) }
            end
          end
          out
        end
      end
    end
  end
end
