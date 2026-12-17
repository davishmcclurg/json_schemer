# frozen_string_literal: true
module JSONSchemer
  class OutputFormat
    def self.to_output_unit(result)
      result.to_output_unit
    end

    def self.short_circuit?
      false
    end
  end
end
