# frozen_string_literal: true
module JSONSchemer
  module OpenAPI31
    module Vocab
      BASE = OpenAPI32::Vocab::BASE.merge(
        'discriminator' => Base::Discriminator
      )
    end
  end
end
