require 'test_helper'

class JSONSchemaTestSuiteTest < Minitest::Test
  OUTPUT_DRAFTS = {
    'draft2020-12' => JSONSchemer.draft202012,
    'draft2019-09' => JSONSchemer.draft201909
  }
  DRAFTS = OUTPUT_DRAFTS.merge(
    'draft7' => JSONSchemer.draft7,
    'draft6' => JSONSchemer.draft6,
    'draft4' => JSONSchemer.draft4
  )
  COMPATIBILITY_BY_DRAFT = {
    'draft2020-12' => 2020,
    'draft2019-09' => 2019,
    'draft7' => 7,
    'draft6' => 6,
    'draft4' => 4
  }

  OUTPUT_SCHEMAS = OUTPUT_DRAFTS.each_with_object({}) do |(draft, _meta_schema), out|
    out[draft] = JSON.parse(Pathname.new(__dir__).join('schemas', 'output', "#{draft}.json").read)
  end
  OUTPUT_SCHEMAS_BY_BASE_URI = OUTPUT_SCHEMAS.each_value.each_with_object({}) do |output_schema, out|
    out[URI(output_schema.fetch('$id'))] = output_schema
  end
  OUTPUT_SCHEMERS_BY_DRAFT_AND_OUTPUT_FORMAT = OUTPUT_SCHEMAS.transform_values do |output_schema|
    output_schema = output_schema.dup
    %w[flag basic detailed verbose].each_with_object({}) do |output_format, out|
      out[output_format] = JSONSchemer.schema(output_schema.merge('$ref' => "#/$defs/#{output_format}"), :regexp_resolver => 'ecma')
    end
  end

  KNOWN_TAGS = ['format-assertion', 'format-annotation']

  DISABLED_TEST_DESCRIPTIONS_BY_FILE = {
    'JSON-Schema-Test-Suite/validation/tests/format-idn-hostname.json' => [
      'a label of only Arabic-Indic digits is invalid',
      'Bidi domain name with a digit-first label is invalid',
      'label starting with a digit before a right-to-left letter is invalid',
      'left-to-right label containing a right-to-left letter is invalid',
      'right-to-left label mixing both digit types is invalid',
      'A-label that decodes to a Bidi rule violation is invalid',
      'non-canonical Punycode that does not re-encode to itself is invalid'
    ],
    'JSON-Schema-Test-Suite/validation/tests/format-regex.json' => [
      'a quantifier with nothing to repeat is invalid',
      'a character class range in reverse order is invalid'
    ],
    'JSON-Schema-Test-Suite/validation/tests/format-uri-template.json' => [
      'an apostrophe in a literal is valid'
    ],
    'JSON-Schema-Test-Suite/validation/tests/optional/bignum.json' => [
      'below the exclusive maximum is valid',
      'above the exclusive minimum is valid',
      'a slightly smaller decimal is invalid',
      'a slightly larger decimal is invalid',
      'distinct high-precision decimals are unique',
      'arrays containing distinct decimals are unique',
      'objects containing distinct decimals are unique'
    ],
    'JSON-Schema-Test-Suite/validation/tests/format-hostname.json' => [
      '"--" in the 3rd and 4th position is valid'
    ]
  }

  def test_json_schema_test_suite
    DRAFTS.each do |draft, meta_schema|
      output_schemers = OUTPUT_SCHEMERS_BY_DRAFT_AND_OUTPUT_FORMAT[draft]

      output = Dir["JSON-Schema-Test-Suite/validation/tests/**/*.json"].each_with_object({}) do |file, file_output|
        file_output[file] = JSON.parse(File.read(file)).fetch('tests').map do |defn|
          tests, schema, compatibility, external_schemas, tags = defn.values_at('tests', 'schema', 'compatibility', 'externalSchemas', 'tags')

          # simplecov:disable
          raise "unknown tags: #{tags}" if tags && (tags - KNOWN_TAGS).any?
          # simplecov:enable

          next if compatibility && !is_compatible(compatibility, COMPATIBILITY_BY_DRAFT.fetch(draft))

          format = !!tags&.include?('format-assertion') || file == 'JSON-Schema-Test-Suite/validation/tests/optional/format-assertion.json'

          ref_resolver = JSONSchemer::CachedResolver.new do |uri|
            if uri.host == 'localhost'
              external_schemas.fetch(uri.to_s)
            else
              JSON.parse(fetch(uri))
            end
          end

          schema = JSON.parse(JSON.generate(schema), :symbolize_names => true) if rand < 0.5

          schemer = JSONSchemer::Schema.new(
            schema,
            :meta_schema => meta_schema,
            :format => format,
            :ref_resolver => ref_resolver,
            :regexp_resolver => 'ecma'
          )

          bundled_schema = schemer.bundle
          # only resolve refs for custom meta schemas (for fetching `$schema` itself)
          bundled_ref_resolver = proc do |uri|
            # simplecov:disable
            raise if JSONSchemer::META_SCHEMA_CALLABLES_BY_BASE_URI_STR.key?(bundled_schema.fetch('$schema'))
            # simplecov:enable
            ref_resolver.call(uri)
          end
          bundled_schemer = JSONSchemer::Schema.new(
            bundled_schema,
            :meta_schema => meta_schema,
            :format => format,
            :ref_resolver => bundled_ref_resolver,
            :regexp_resolver => 'ecma'
          )

          assert(schemer.valid_schema?)
          assert(JSONSchemer.valid_schema?(schema, :meta_schema => meta_schema, :ref_resolver => ref_resolver))
          assert(bundled_schemer.valid_schema?)
          assert(JSONSchemer.valid_schema?(bundled_schema, :meta_schema => meta_schema, :ref_resolver => bundled_ref_resolver))

          tests.map do |test|
            next if DISABLED_TEST_DESCRIPTIONS_BY_FILE[file]&.include?(test.fetch('description'))

            data, valid = test.values_at('data', 'valid')

            message = JSON.pretty_generate('file' => file, 'description' => defn.fetch('description'), 'schema' => schema, 'test' => test)

            data = JSON.parse(JSON.generate(data), :symbolize_names => true) if rand < 0.5

            assert_equal(valid, schemer.valid?(data), message)
            assert_equal(valid, schemer.validate(data, :output_format => 'basic').fetch('valid'), message)
            assert_equal(valid, bundled_schemer.valid?(data), message)

            output_schemers&.each do |output_format, output_schemer|
              output = schemer.validate(data, :output_format => output_format, :resolve_enumerators => true)
              assert(output_schemer.valid?(output))
            end

            errors = schemer.validate(data, :output_format => 'classic').to_a
            bundled_errors = bundled_schemer.validate(data, :output_format => 'classic').to_a

            assert_equal(
              errors.map { |error| error.slice('data', 'data_pointer', 'type', 'error', 'details') },
              bundled_errors.map { |error| error.slice('data', 'data_pointer', 'type', 'error', 'details') }
            )

            errors.each { |error| error.delete('error') }

            errors
          rescue
            # simplecov:disable
            puts message
            raise
            # simplecov:enable
          end
        end
      end

      # fixture = Pathname.new(__dir__).join('fixtures', "#{draft}.json")
      # # simplecov:disable
      # if ENV['WRITE_FIXTURES'] == 'true'
      #   fixture.write("#{JSON.pretty_generate(output)}\n")
      # else
      #   assert_equal(output, JSON.parse(fixture.read))
      # end
      # # simplecov:enable
    end
  end

  def test_json_schema_test_suite_annotations
    DRAFTS.each do |draft, _meta_schema|
      Dir["JSON-Schema-Test-Suite/annotations/tests/**/*.json"].each do |file|
        JSON.parse(File.read(file)).fetch('suite').each do |defn|
          tests, schema, compatibility, _external_schemas = defn.values_at('tests', 'schema', 'compatibility', 'externalSchemas')

          next if compatibility && !is_compatible(compatibility, COMPATIBILITY_BY_DRAFT.fetch(draft))

          schemer = JSONSchemer.schema(schema, :content => false, :regexp_resolver => 'ecma')

          tests.each do |test|
            instance, assertions = test.values_at('instance', 'assertions')

            output = schemer.validate(instance, :output_format => 'basic', :resolve_enumerators => true)

            annotations = output.fetch('annotations').each_with_object({}) do |output_unit, out|
              instance_location, absolute_keyword_location, annotation = output_unit.values_at('instanceLocation', 'absoluteKeywordLocation', 'annotation')
              next unless annotation

              # JSON-Schema-Test-Suite/annotations/tests/core.json
              # references schemas (by pointer) relative to root, instead of using `keywordLocation` or `absoluteKeywordLocation`
              # so look up the schema by absolute uri and find the relative pointer
              schema_uri = URI(absolute_keyword_location)
              schema_location, _, keyword = schema_uri.fragment.rpartition('/')
              schema_uri.fragment = schema_location
              schema_pointer = schemer.ref(schema_uri).schema_pointer
              schema_pointer = "##{JSONSchemer::Format.fragment_encode(schema_pointer)}"

              out[instance_location] ||= {}
              out[instance_location][keyword] ||= {}
              out[instance_location][keyword][schema_pointer] ||= []
              out[instance_location][keyword][schema_pointer] << annotation
            end

            message = JSON.pretty_generate('file' => file, 'description' => defn.fetch('description'), 'schema' => schema, 'test' => test, 'annotations' => annotations)

            assertions.each do |assertion|
              location, keyword, expected = assertion.values_at('location', 'keyword', 'expected')

              if expected.empty?
                assert_nil(annotations.dig(location, keyword), "#{message}\nassertion: #{assertion}")
              else
                expected.each do |schema_pointer, annotation|
                  assert_includes(
                    annotations.dig(location, keyword, schema_pointer) || [],
                    annotation,
                    "#{message}\nassertion: #{assertion}\nschema_pointer: #{schema_pointer}\nannotation: #{annotation}"
                  )
                end
              end
            end
          rescue
            # simplecov:disable
            puts message
            raise
            # simplecov:enable
          end
        end
      end
    end
  end

  def test_meta_schemas
    JSONSchemer::META_SCHEMA_CALLABLES_BY_BASE_URI_STR.transform_values(&:call).each_value do |schemer|
      assert(schemer.valid_schema?)
      assert(JSONSchemer.valid_schema?(schemer.value))
    end
  end

private

  # https://github.com/json-schema-org/JSON-Schema-Test-Suite/blob/c03f61e290a7f2d36f31ec16d2570c391c594797/validation/README.md?plain=1#L151-L169
  # FUNCTION isCompatible(compatibility, versionUnderTest):
  #     isValid = true

  #     FOR EACH constraint IN SPLIT(compatibility, ","):
  #         (operator, version) = PARSE constraint

  #         SWITCH operator:
  #             CASE "":
  #                 isValid = (versionUnderTest >= version)
  #             CASE "<=":
  #                 isValid = (versionUnderTest <= version)
  #             CASE "=":
  #                 isValid = (versionUnderTest == version)

  #         // IMPORTANT!
  #         IF versionUnderTest <= version:
  #             BREAK

  #     RETURN isValid
  def is_compatible(compatibility, version_under_test)
    is_valid = true

    compatibility.split(',').each do |constraint|
      operator, _, version = constraint.partition(/\b/)
      version = Integer(version)

      is_valid = case operator
      when ''
        version_under_test >= version
      when '<='
        version_under_test <= version
      when '='
        version_under_test == version
      else
        # simplecov:disable
        raise "unknown operator: #{operator}"
        # simplecov:enable
      end

      break if version_under_test <= version
    end

    is_valid
  end
end
