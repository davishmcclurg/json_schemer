# frozen_string_literal: true
module JSONSchemer
  module OpenAPI31
    module Vocab
      module Base
        class Discriminator < OpenAPI32::Vocab::Base::Discriminator
          def default_mapping
            nil
          end
        end
      end
    end
  end
end
