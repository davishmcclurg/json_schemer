require 'test_helper'

class OpenAPITest < Minitest::Test
  MAX_INT32 = 2.pow(31) - 1
  MAX_INT64 = 2.pow(63) - 1
  MAX_INT_WITH_ACCURATE_FLOAT = 2.pow(53)

  CAT_SCHEMA = {
    'type' => 'object',
    'properties' => {
      'name' => {
        'type' => 'string'
      }
    }
  }
  DOG_SCHEMA = {
    'properties' => {
      'bark' => {
        'type' => 'string'
      }
    }
  }
  LIZARD_SCHEMA = {
    'properties' => {
      'petType' => {
        'type' => 'string'
      },
      'lovesRocks' => {
        'type' => 'boolean'
      }
    }
  }
  STRICT_LIZARD_SCHEMA = LIZARD_SCHEMA.merge('additionalProperties' => false)
  MONSTER_SCHEMA = {
    'properties' => {
      'hungry' => {
        'type' => 'boolean'
      }
    }
  }

  CAT = {
    'id' => 12345,
    'petType' => 'Cat'
  }
  MISTY = {
    'petType' => 'Cat',
    'name' => 'misty'
  }
  INVALID_CAT = {
    'petType' => 'Cat',
    'name' => 1
  }
  DOG = {
    'petType' => 'Dog',
    'bark' => 'soft'
  }
  INVALID_DOG = {
    'petType' => 'Dog',
    'bark' => 1
  }
  LIZARD = {
    'petType' => 'Lizard',
    'lovesRocks' => true
  }
  INVALID_LIZARD = {
    'petType' => 'Lizard',
    'lovesRocks' => 'yes'
  }
  MONSTER = {
    'petType' => 'monster',
    'hungry' => true
  }
  INVALID_MONSTER = {
    'petType' => 'monster',
    'hungry' => 'kinda'
  }

  def self.multi_version_test(name, &block)
    define_method("test_#{name}_31") { instance_exec('3.1.0', JSONSchemer.openapi31, &block) }
    define_method("test_#{name}_32") { instance_exec('3.2.0', JSONSchemer.openapi32, &block) }
  end

  multi_version_test(:discriminator_specification_example) do |version|
    openapi = {
      'openapi' => version,
      'components' => {
        'schemas' => {
          'Pet' => {
            'type' => 'object',
            'discriminator' => {
              'propertyName' => 'petType'
            },
            'properties' => {
              'name' => {
                'type' => 'string'
              },
              'petType' => {
                'type' => 'string'
              }
            },
            'required' => [
              'name',
              'petType'
            ]
          },
          'Cat' => {
            'description' => 'A representation of a cat. Note that `Cat` will be used as the discriminator value.',
            'allOf' => [
              {
                '$ref' => '#/components/schemas/Pet'
              },
              {
                'type' => 'object',
                'properties' => {
                  'huntingSkill' => {
                    'type' => 'string',
                    'description' => 'The measured skill for hunting',
                    'default' => 'lazy',
                    'enum' => [
                      'clueless',
                      'lazy',
                      'adventurous',
                      'aggressive'
                    ]
                  }
                },
                'required' => [
                  'huntingSkill'
                ]
              }
            ]
          },
          'Dog' => {
            'description' => 'A representation of a dog. Note that `Dog` will be used as the discriminator value.',
            'allOf' => [
              {
                '$ref' => '#/components/schemas/Pet'
              },
              {
                'type' => 'object',
                'properties' => {
                  'packSize' => {
                    'type' => 'integer',
                    'format' => 'int32',
                    'description' => 'the size of the pack the dog is from',
                    'default' => 0,
                    'minimum' => 0
                  }
                },
                'required' => [
                  'packSize'
                ]
              }
            ]
          }
        }
      }
    }

    schemer = JSONSchemer.openapi(openapi).schema('Pet')

    george = {
      'petType' => 'Cat',
      'name' => 'George',
      'huntingSkill' => 'aggressive'
    }
    pj = {
      'petType' => 'Cat',
      'name' => 'PJ',
      'huntingSkill' => 'clueless'
    }
    edie = {
      'petType' => 'Dog',
      'name' => 'Edie',
      'packSize' => 2
    }
    ray = {
      'petType' => 'Dog',
      'name' => 'Ray',
      'packSize' => 2
    }
    missing_hunting_skill = {
      'petType' => 'Cat',
      'name' => 'Peace'
    }
    invalid_hunting_skill = {
      'petType' => 'Cat',
      'name' => 'Maverick',
      'huntingSkill' => 'untamed'
    }
    missing_pack_size = {
      'petType' => 'Dog',
      'name' => 'Loner'
    }
    invalid_pack_size = {
      'petType' => 'Dog',
      'name' => 'Heaven',
      'packSize' => 2.pow(31)
    }
    missing_pet_type = {
      'name' => 'Brian'
    }
    missing_name = {
      'petType' => 'Cat'
    }
    invalid_pet_type = {
      'petType' => 'Rock',
      'name' => 'Crystal'
    }

    assert(schemer.valid_schema?)
    assert(schemer.valid?(george))
    assert(schemer.valid?(pj))
    assert(schemer.valid?(edie))
    assert(schemer.valid?(ray))
    assert_equal([['required', '/components/schemas/Cat/allOf/1']], schemer.validate(missing_hunting_skill).map { |error| error.values_at('type', 'schema_pointer') })
    assert_equal([['enum', '/components/schemas/Cat/allOf/1/properties/huntingSkill']], schemer.validate(invalid_hunting_skill).map { |error| error.values_at('type', 'schema_pointer') })
    assert_equal([['required', '/components/schemas/Dog/allOf/1']], schemer.validate(missing_pack_size).map { |error| error.values_at('type', 'schema_pointer') })
    assert_equal([['format', '/components/schemas/Dog/allOf/1/properties/packSize']], schemer.validate(invalid_pack_size).map { |error| error.values_at('type', 'schema_pointer') })
    assert_equal([['discriminator', '/components/schemas/Pet'], ['required', '/components/schemas/Pet']], schemer.validate(missing_pet_type).map { |error| error.values_at('type', 'schema_pointer') })
    assert_equal([['required', '/components/schemas/Cat/allOf/1'], ['required', '/components/schemas/Pet']], schemer.validate(missing_name).map { |error| error.values_at('type', 'schema_pointer') })
    assert_equal([['discriminator', '/components/schemas/Pet']], schemer.validate(invalid_pet_type).map { |error| error.values_at('type', 'schema_pointer') })
  end

  multi_version_test(:all_of_discriminator) do |version|
    openapi = {
      'openapi' => version,
      'components' => {
        'schemas' => {
          'Pet' => {
            'type' => 'object',
            'required' => ['petType'],
            'properties' => {
              'petType' => {
                'type' => 'string'
              }
            },
            'discriminator' => {
              'propertyName' => 'petType',
              'mapping' => {
                'dog' => 'Dog'
              }
            }
          },
          'Cat' => {
            'allOf' => [
              { '$ref' => '#/components/schemas/Pet' },
              CAT_SCHEMA
            ]
          },
          'Dog' => {
            'allOf' => [
              { '$ref' => '#/components/schemas/Pet' },
              DOG_SCHEMA
            ]
          },
          'Lizard' => {
            'allOf' => [
              { '$ref' => '#/components/schemas/Pet' },
              LIZARD_SCHEMA
            ]
          }
        }
      }
    }

    schemer = JSONSchemer.openapi(openapi).schema('Pet')

    assert(schemer.valid_schema?)
    assert(schemer.valid?(CAT))
    assert(schemer.valid?(MISTY))
    assert_equal(['/components/schemas/Cat/allOf/1/properties/name'], schemer.validate(INVALID_CAT).map { |error| error.fetch('schema_pointer') })
    assert(schemer.valid?(DOG))
    assert_equal(['/components/schemas/Dog/allOf/1/properties/bark'], schemer.validate(INVALID_DOG).map { |error| error.fetch('schema_pointer') })
    assert(schemer.valid?(LIZARD))
    assert_equal(['/components/schemas/Lizard/allOf/1/properties/lovesRocks'], schemer.validate(INVALID_LIZARD).map { |error| error.fetch('schema_pointer') })
  end

  multi_version_test(:any_of_discriminator) do |version|
    openapi = {
      'openapi' => version,
      'components' => {
        'schemas' => {
          'MyResponseType' => {
            'anyOf' => [
              { '$ref' => '#/components/schemas/Cat' },
              { '$ref' => '#/components/schemas/Dog' },
              { '$ref' => '#/components/schemas/Lizard' }
            ],
            'discriminator' => {
              'propertyName' => 'petType'
            }
          },
          'Cat' => CAT_SCHEMA,
          'Dog' => DOG_SCHEMA,
          'Lizard' => LIZARD_SCHEMA
        }
      }
    }

    schemer = JSONSchemer.openapi(openapi).schema('MyResponseType')

    assert(schemer.valid_schema?)
    assert(schemer.valid?(CAT))
    assert(schemer.valid?(MISTY))
    assert_equal(['/components/schemas/Cat/properties/name'], schemer.validate(INVALID_CAT).map { |error| error.fetch('schema_pointer') })
    assert(schemer.valid?(DOG))
    assert_equal(['/components/schemas/Dog/properties/bark'], schemer.validate(INVALID_DOG).map { |error| error.fetch('schema_pointer') })
    assert(schemer.valid?(LIZARD))
    assert_equal(['/components/schemas/Lizard/properties/lovesRocks'], schemer.validate(INVALID_LIZARD).map { |error| error.fetch('schema_pointer') })
  end

  multi_version_test(:one_of_discriminator) do |version|
    openapi = {
      'openapi' => version,
      'components' => {
        'schemas' => {
          'MyResponseType' => {
            'oneOf' => [
              { '$ref' => '#/components/schemas/Cat' },
              { '$ref' => '#/components/schemas/Dog' },
              { '$ref' => '#/components/schemas/Lizard' }
            ],
            'discriminator' => {
              'propertyName' => 'petType'
            }
          },
          'Cat' => CAT_SCHEMA,
          'Dog' => DOG_SCHEMA,
          'Lizard' => LIZARD_SCHEMA
        }
      }
    }

    schemer = JSONSchemer.openapi(openapi).schema('MyResponseType')

    assert(schemer.valid_schema?)
    assert(schemer.valid?(CAT))
    assert(schemer.valid?(MISTY))
    assert_equal(['/components/schemas/Cat/properties/name'], schemer.validate(INVALID_CAT).map { |error| error.fetch('schema_pointer') })
    assert(schemer.valid?(DOG))
    assert_equal(['/components/schemas/Dog/properties/bark'], schemer.validate(INVALID_DOG).map { |error| error.fetch('schema_pointer') })
    assert(schemer.valid?(LIZARD))
    assert_equal(['/components/schemas/Lizard/properties/lovesRocks'], schemer.validate(INVALID_LIZARD).map { |error| error.fetch('schema_pointer') })
  end

  multi_version_test(:all_any_one_without_discriminator) do |_version, meta_schema|
    assert(JSONSchemer.schema({ 'allOf' => [true, true, true] }, :meta_schema => meta_schema).valid?({}))
    refute(JSONSchemer.schema({ 'allOf' => [true, true, false] }, :meta_schema => meta_schema).valid?({}))
    assert(JSONSchemer.schema({ 'anyOf' => [true, true, false] }, :meta_schema => meta_schema).valid?({}))
    refute(JSONSchemer.schema({ 'anyOf' => [false, false, false] }, :meta_schema => meta_schema).valid?({}))
    assert(JSONSchemer.schema({ 'oneOf' => [true, false, false] }, :meta_schema => meta_schema).valid?({}))
    refute(JSONSchemer.schema({ 'oneOf' => [true, true, false] }, :meta_schema => meta_schema).valid?({}))
  end

  multi_version_test(:all_of_discriminator_without_all_of) do |version|
    openapi = {
      'openapi' => version,
      'components' => {
        'schemas' => {
          'Pet' => {
            'type' => 'object',
            'required' => ['petType'],
            'properties' => {
              'petType' => {
                'type' => 'string'
              }
            },
            'discriminator' => {
              'propertyName' => 'petType'
            }
          },
          'Cat' => CAT_SCHEMA
        }
      }
    }

    schemer = JSONSchemer.openapi(openapi).schema('Pet')

    assert(schemer.valid_schema?)
    assert(schemer.valid?(CAT))
    assert(schemer.valid?(MISTY))
    assert_equal(['/components/schemas/Cat/properties/name'], schemer.validate(INVALID_CAT).map { |error| error.fetch('schema_pointer') })
  end

  multi_version_test(:all_of_discriminator_subclass_schemas_work_on_their_own) do |version|
    openapi = {
      'openapi' => version,
      'components' => {
        'schemas' => {
          'Pet' => {
            'type' => 'object',
            'required' => ['petType'],
            'properties' => {
              'petType' => {
                'type' => 'string'
              }
            },
            'discriminator' => {
              'propertyName' => 'petType'
            }
          },
          'Cat' => {
            'allOf' => [
              { '$ref' => '#/components/schemas/Pet' },
              CAT_SCHEMA
            ]
          }
        }
      }
    }

    schemer = JSONSchemer.openapi(openapi).schema('Cat')

    assert(schemer.valid_schema?)
    assert(schemer.valid?(CAT))
    assert(schemer.valid?(MISTY))
    assert_equal(['/components/schemas/Cat/allOf/1/properties/name'], schemer.validate(INVALID_CAT).map { |error| error.fetch('schema_pointer') })
    assert_equal([['discriminator', '/components/schemas/Pet'], ['required', '/components/schemas/Pet']], schemer.validate({}).map { |error| error.values_at('type', 'schema_pointer') })
  end

  multi_version_test(:all_of_discriminator_with_non_discriminator_ref) do |version|
    openapi = {
      'openapi' => version,
      'components' => {
        'schemas' => {
          'Pet' => {
            'type' => 'object',
            'required' => ['petType'],
            'properties' => {
              'petType' => {
                'type' => 'string'
              }
            },
            'discriminator' => {
              'propertyName' => 'petType'
            }
          },
          'Cat' => {
            'allOf' => [
              { '$ref' => '#/components/schemas/Pet' },
              { '$ref' => '#/components/schemas/Other' },
              CAT_SCHEMA
            ]
          },
          'Other' => {
            'required' => ['other'],
          }
        }
      }
    }

    schemer = JSONSchemer.openapi(openapi).schema('Cat')

    assert(schemer.valid_schema?)
    refute(schemer.valid?(CAT))
    assert(schemer.valid?(CAT.merge('other' => 'y')))
    assert_equal(['/components/schemas/Other', '/components/schemas/Cat/allOf/2/properties/name'], schemer.validate(INVALID_CAT).map { |error| error.fetch('schema_pointer') })
    assert_equal([['discriminator', '/components/schemas/Pet'], ['required', '/components/schemas/Pet'], ['required', '/components/schemas/Other']], schemer.validate({}).map { |error| error.values_at('type', 'schema_pointer') })
  end

  multi_version_test(:all_of_discriminator_with_remote_ref) do |_version, meta_schema|
    schema = {
      '$id' => 'http://example.com/schema',
      'discriminator' => {
        'propertyName' => 'petType',
        'mapping' => {
          'Dog' => 'http://example.com/dog'
        }
      }
    }
    schemer = JSONSchemer.schema(
      schema,
      :meta_schema => meta_schema,
      :ref_resolver => {
        URI('http://example.com/schema') => schema,
        URI('http://example.com/cat') => {
          'allOf' => [
            { '$ref' => 'http://example.com/schema' },
            CAT_SCHEMA
          ]
        },
        URI('http://example.com/dog') => {
          'allOf' => [
            { '$ref' => 'http://example.com/schema' },
            DOG_SCHEMA
          ]
        }
      }.to_proc
    )

    assert(schemer.valid_schema?)
    refute(schemer.valid?(CAT))
    assert(schemer.valid?(CAT.merge('petType' => 'http://example.com/cat')))
    assert(schemer.valid?(DOG))

    invalid_cat = INVALID_CAT.merge('petType' => 'http://example.com/cat')
    invalid_cat_result = schemer.validate(invalid_cat, output_format: 'basic', resolve_enumerators: true)
    assert_equal('/discriminator/allOf/1/properties/name/type', invalid_cat_result.dig('errors', 0, 'keywordLocation'))
    assert_equal('http://example.com/cat#/allOf/1/properties/name/type', invalid_cat_result.dig('errors', 0, 'absoluteKeywordLocation'))

    invalid_dog_result = schemer.validate(INVALID_DOG, output_format: 'basic', resolve_enumerators: true)
    assert_equal('/discriminator/allOf/1/properties/bark/type', invalid_dog_result.dig('errors', 0, 'keywordLocation'))
    assert_equal('http://example.com/dog#/allOf/1/properties/bark/type', invalid_dog_result.dig('errors', 0, 'absoluteKeywordLocation'))
  end

  multi_version_test(:any_of_discriminator_without_matching_schema) do |version|
    openapi = {
      'openapi' => version,
      'components' => {
        'schemas' => {
          'MyResponseType' => {
            'anyOf' => [
              { '$ref' => '#/components/schemas/Cat' },
              { '$ref' => '#/components/schemas/Dog' }
            ],
            'discriminator' => {
              'propertyName' => 'petType'
            }
          },
          'Cat' => CAT_SCHEMA,
          'Dog' => DOG_SCHEMA,
          'Lizard' => LIZARD_SCHEMA
        }
      }
    }

    schemer = JSONSchemer.openapi(openapi).schema('MyResponseType')

    assert(schemer.valid_schema?)
    assert(schemer.valid?(CAT))
    assert(schemer.valid?(MISTY))
    assert_equal(['/components/schemas/Cat/properties/name'], schemer.validate(INVALID_CAT).map { |error| error.fetch('schema_pointer') })
    assert(schemer.valid?(DOG))
    assert_equal(['/components/schemas/Dog/properties/bark'], schemer.validate(INVALID_DOG).map { |error| error.fetch('schema_pointer') })
    assert_equal([['discriminator', '/components/schemas/MyResponseType']], schemer.validate(LIZARD).map { |error| error.values_at('type', 'schema_pointer') })
    assert_equal([['discriminator', '/components/schemas/MyResponseType']], schemer.validate(INVALID_LIZARD).map { |error| error.values_at('type', 'schema_pointer') })
  end

  multi_version_test(:one_of_discriminator_without_matching_schema) do |version|
    openapi = {
      'openapi' => version,
      'components' => {
        'schemas' => {
          'MyResponseType' => {
            'oneOf' => [
              { '$ref' => '#/components/schemas/Cat' },
              { '$ref' => '#/components/schemas/Dog' }
            ],
            'discriminator' => {
              'propertyName' => 'petType'
            }
          },
          'Cat' => CAT_SCHEMA,
          'Dog' => DOG_SCHEMA,
          'Lizard' => LIZARD_SCHEMA
        }
      }
    }

    schemer = JSONSchemer.openapi(openapi).schema('MyResponseType')

    assert(schemer.valid_schema?)
    assert(schemer.valid?(CAT))
    assert(schemer.valid?(MISTY))
    assert_equal(['/components/schemas/Cat/properties/name'], schemer.validate(INVALID_CAT).map { |error| error.fetch('schema_pointer') })
    assert(schemer.valid?(DOG))
    assert_equal(['/components/schemas/Dog/properties/bark'], schemer.validate(INVALID_DOG).map { |error| error.fetch('schema_pointer') })
    assert_equal([['discriminator', '/components/schemas/MyResponseType']], schemer.validate(LIZARD).map { |error| error.values_at('type', 'schema_pointer') })
    assert_equal([['discriminator', '/components/schemas/MyResponseType']], schemer.validate(INVALID_LIZARD).map { |error| error.values_at('type', 'schema_pointer') })
  end

  multi_version_test(:any_of_discriminator_ignores_nested_schemas) do |version|
    openapi = {
      'openapi' => version,
      'components' => {
        'schemas' => {
          'MyResponseType' => {
            'anyOf' => [
              { '$ref' => '#/components/schemas/Cat' },
              { '$ref' => '#/components/schemas/Cat/$defs/nah' }
            ],
            'discriminator' => {
              'propertyName' => 'petType'
            }
          },
          'Cat' => CAT_SCHEMA.merge('$defs' => { 'nah' => {} })
        }
      }
    }

    schemer = JSONSchemer.openapi(openapi).schema('MyResponseType')

    assert(schemer.valid_schema?)
    assert(schemer.valid?(CAT))
    refute(schemer.valid?(CAT.merge('petType' => 'nah')))
    refute(schemer.valid?(CAT.merge('petType' => 'Cat/$defs/nah')))
  end

  multi_version_test(:one_of_discriminator_ignores_nested_schemas) do |version|
    openapi = {
      'openapi' => version,
      'components' => {
        'schemas' => {
          'MyResponseType' => {
            'oneOf' => [
              { '$ref' => '#/components/schemas/Cat' },
              { '$ref' => '#/components/schemas/Cat/$defs/nah' }
            ],
            'discriminator' => {
              'propertyName' => 'petType'
            }
          },
          'Cat' => CAT_SCHEMA.merge('$defs' => { 'nah' => {} })
        }
      }
    }

    schemer = JSONSchemer.openapi(openapi).schema('MyResponseType')

    assert(schemer.valid_schema?)
    assert(schemer.valid?(CAT))
    refute(schemer.valid?(CAT.merge('petType' => 'nah')))
    refute(schemer.valid?(CAT.merge('petType' => 'Cat/$defs/nah')))
  end

  multi_version_test(:discrimator_mapping) do |version|
    openapi = {
      'openapi' => version,
      'components' => {
        'schemas' => {
          'MyResponseType' => {
            'oneOf' => [
              { '$ref' => '#/components/schemas/Cat' },
              { '$ref' => '#/components/schemas/Dog' }
            ],
            'discriminator' => {
              'propertyName' => 'petType',
              'mapping' => {
                'c' => '#/components/schemas/Cat',
                'd' => 'Dog',
                'dog' => 'Dog'
              }
            },
          },
          'Cat' => CAT_SCHEMA,
          'Dog' => DOG_SCHEMA
        }
      }
    }

    schemer = JSONSchemer.openapi(openapi).schema('MyResponseType')

    assert(schemer.valid_schema?)
    assert(schemer.valid?(CAT.merge('petType' => 'c')))
    refute(schemer.valid?(MISTY.merge('petType' => 'Cat')))
    assert_equal(['/components/schemas/Cat/properties/name'], schemer.validate(INVALID_CAT.merge('petType' => 'c')).map { |error| error.fetch('schema_pointer') })
    assert(schemer.valid?(DOG.merge('petType' => 'd')))
    assert_equal(['/components/schemas/Dog/properties/bark'], schemer.validate(INVALID_DOG.merge('petType' => 'dog')).map { |error| error.fetch('schema_pointer') })
  end

  multi_version_test(:non_json_pointer_discriminator) do |version|
    openapi = {
      'openapi' => version,
      'components' => {
        'schemas' => {
          'MyResponseType' => {
            'oneOf' => [
              { '$ref' => '#/components/schemas/Cat' },
              { '$ref' => '#/components/schemas/Dog' },
              { '$ref' => '#/components/schemas/Lizard' },
              { '$ref' => 'https://gigantic-server.com/schemas/Monster/schema.json' }
            ],
            'discriminator' => {
              'propertyName' => 'petType',
              'mapping' => {
                'dog' => '#/components/schemas/Dog',
                'monster' => 'https://gigantic-server.com/schemas/Monster/schema.json'
              }
            }
          },
          'Cat' => CAT_SCHEMA,
          'Dog' => DOG_SCHEMA,
          'Lizard' => LIZARD_SCHEMA
        }
      }
    }

    refs = {
      URI('https://gigantic-server.com/schemas/Monster/schema.json') => MONSTER_SCHEMA
    }

    schemer = JSONSchemer.openapi(openapi, :ref_resolver => refs.to_proc).schema('MyResponseType')

    assert(schemer.valid_schema?)
    assert(schemer.valid?(CAT))
    assert(schemer.valid?(MISTY))
    assert_equal(['/components/schemas/Cat/properties/name'], schemer.validate(INVALID_CAT).map { |error| error.fetch('schema_pointer') })
    refute(schemer.valid?(DOG))
    assert_equal(['/components/schemas/MyResponseType'], schemer.validate(INVALID_DOG).map { |error| error.fetch('schema_pointer') })
    assert_equal(['/components/schemas/Dog/properties/bark'], schemer.validate(INVALID_DOG.merge('petType' => 'dog')).map { |error| error.fetch('schema_pointer') })
    assert(schemer.valid?(LIZARD))
    assert_equal(['/components/schemas/Lizard/properties/lovesRocks'], schemer.validate(INVALID_LIZARD).map { |error| error.fetch('schema_pointer') })
    assert(schemer.valid?(MONSTER))
    assert_equal(['/properties/hungry'], schemer.validate(INVALID_MONSTER).map { |error| error.fetch('schema_pointer') })
    refute(schemer.valid?(INVALID_MONSTER))
  end

  multi_version_test(:discriminator_non_object_and_missing_property_name) do |_version, meta_schema|
    schemer = JSONSchemer.schema(
      {
        'anyOf' => [{ '$ref' => '#/components/schemas/z' }],
        'discriminator' => { 'propertyName' => 'x' },
        'components' => { 'schemas' => { 'z' => true } },
      },
      :meta_schema => meta_schema
    )
    refute(schemer.valid?(1))
    refute(schemer.valid?({ 'y' => 'z' }))
    assert(schemer.valid?({ 'x' => 'z' }))
  end

  multi_version_test(:discriminator_nullable) do |_version, meta_schema|
    cat = { id: 1, type: 'cat', meow: 'Meow' }
    dog = { id: 1, type: 'dog', bark: 'Woof' }
    junk = { id: 1, type: 'cat', junk: 'junk' }

    refs = {
      URI('json-schemer://schema/cat') => {
        type: 'object',
        properties: {
          id: {
            type: 'integer',
          },
          type: {
            type: 'string',
            const: 'cat',
          },
          meow: {
            type: 'string',
          },
        },
        required: %w[id type meow],
      },
      URI('json-schemer://schema/dog') => {
        type: 'object',
        properties: {
          id: {
            type: 'integer',
          },
          type: {
            type: 'string',
            const: 'dog',
          },
          bark: {
            type: 'string',
          },
        },
        required: %w[id type bark],
      },
    }

    nullable_union_schema = {
      oneOf: [
        { type: 'null' },
        {
          oneOf: [{ '$ref': 'cat' }, { '$ref': 'dog' }],
          discriminator: {
            propertyName: 'type',
            mapping: {
              cat: 'cat',
              dog: 'dog',
            },
          },
        },
      ],
    }

    nullable_union_schemer = JSONSchemer.schema(
      nullable_union_schema,
      meta_schema: meta_schema.base_uri.to_s,
      ref_resolver: refs.to_proc,
    )

    assert(nullable_union_schemer.valid?(cat))
    assert(nullable_union_schemer.valid?(dog))
    refute(nullable_union_schemer.valid?(junk))
    assert(nullable_union_schemer.valid?(nil))

    non_nullable_union_schema = {
      oneOf: [{ '$ref': 'cat' }, { '$ref': 'dog' }],
      discriminator: {
        propertyName: 'type',
        mapping: {
          cat: 'cat',
          dog: 'dog',
        },
      },
    }

    non_nullable_union_schemer = JSONSchemer.schema(
      non_nullable_union_schema,
      meta_schema: meta_schema.base_uri.to_s,
      ref_resolver: refs.to_proc,
    )

    assert(non_nullable_union_schemer.valid?(cat))
    assert(non_nullable_union_schemer.valid?(dog))
    refute(non_nullable_union_schemer.valid?(junk))
    refute(non_nullable_union_schemer.valid?(nil))
  end

  multi_version_test(:openapi_formats) do |_version, meta_schema|
    schema = {
      'properties' => {
        'a' => { 'format' => 'int32' },
        'b' => { 'format' => 'int64' },
        'c' => { 'format' => 'float' },
        'd' => { 'format' => 'double' },
        'e' => { 'format' => 'password' }
      }
    }

    schemer = JSONSchemer.schema(schema, :meta_schema => meta_schema)

    assert(schemer.valid_schema?)
    # int32
    assert(schemer.valid?({ 'a' => MAX_INT32 }))
    assert(schemer.valid?({ 'a' => MAX_INT32.to_f }))
    assert(schemer.valid?({ 'a' => MAX_INT32.to_s }))
    refute(schemer.valid?({ 'a' => 2.pow(31) }))
    refute(schemer.valid?({ 'a' => 2.pow(31).to_f }))
    # int64
    assert(schemer.valid?({ 'b' => MAX_INT64 }))
    assert(schemer.valid?({ 'b' => MAX_INT_WITH_ACCURATE_FLOAT }))
    assert(schemer.valid?({ 'b' => MAX_INT_WITH_ACCURATE_FLOAT.to_f }))
    assert(schemer.valid?({ 'a' => MAX_INT64.to_s }))
    refute(schemer.valid?({ 'b' => 2.pow(63) }))
    refute(schemer.valid?({ 'b' => 2.pow(63).to_f }))
    # float
    assert(schemer.valid?({ 'c' => 2.0 }))
    assert(schemer.valid?({ 'c' => 2.to_s }))
    refute(schemer.valid?({ 'c' => 2 }))
    # double
    assert(schemer.valid?({ 'd' => 2.0 }))
    assert(schemer.valid?({ 'd' => 2.to_s }))
    refute(schemer.valid?({ 'd' => 2 }))
    # password
    assert(schemer.valid?({ 'e' => 'anything' }))
    assert(schemer.valid?({ 'e' => 2 }))
  end

  multi_version_test(:openapi31_formats_with_type) do |_version, meta_schema|
    schema = {
      'properties' => {
        'a' => { 'type' => 'integer', 'format' => 'int32' },
        'b' => { 'type' => 'integer', 'format' => 'int64' },
        'c' => { 'type' => 'number', 'format' => 'float' },
        'd' => { 'type' => 'number', 'format' => 'double' },
        'e' => { 'type' => 'string', 'format' => 'password' }
      }
    }

    schemer = JSONSchemer.schema(schema, :meta_schema => meta_schema)

    assert(schemer.valid_schema?)
    # int32
    assert(schemer.valid?({ 'a' => MAX_INT32 }))
    assert(schemer.valid?({ 'a' => MAX_INT32.to_f }))
    refute(schemer.valid?({ 'a' => 2.pow(31) }))
    refute(schemer.valid?({ 'a' => 2.pow(31).to_f }))
    # int64
    assert(schemer.valid?({ 'b' => MAX_INT64 }))
    assert(schemer.valid?({ 'b' => MAX_INT_WITH_ACCURATE_FLOAT }))
    assert(schemer.valid?({ 'b' => MAX_INT_WITH_ACCURATE_FLOAT.to_f }))
    refute(schemer.valid?({ 'b' => 2.pow(63) }))
    refute(schemer.valid?({ 'b' => 2.pow(63).to_f }))
    # float
    assert(schemer.valid?({ 'c' => 2.0 }))
    refute(schemer.valid?({ 'c' => 2 }))
    # double
    assert(schemer.valid?({ 'd' => 2.0 }))
    refute(schemer.valid?({ 'd' => 2 }))
    # password
    assert(schemer.valid?({ 'e' => 'anything' }))
    refute(schemer.valid?({ 'e' => 2 }))
  end

  multi_version_test(:openapi31_formats_with_multiple_types) do |_version, meta_schema|
    schema = {
      'properties' => {
        'a' => { 'type' => ['integer', 'null'], 'format' => 'int32' },
        'b' => { 'type' => ['integer', 'null'], 'format' => 'int64' },
        'c' => { 'type' => ['number', 'null'], 'format' => 'float' },
        'd' => { 'type' => ['number', 'null'], 'format' => 'double' },
        'e' => { 'type' => ['string', 'null'], 'format' => 'password' }
      }
    }

    schemer = JSONSchemer.schema(schema, :meta_schema => meta_schema)

    assert(schemer.valid_schema?)
    # int32
    assert(schemer.valid?({ 'a' => MAX_INT32 }))
    assert(schemer.valid?({ 'a' => nil }))
    refute(schemer.valid?({ 'a' => 2.pow(31) }))
    # int64
    assert(schemer.valid?({ 'b' => MAX_INT64 }))
    assert(schemer.valid?({ 'b' => nil }))
    refute(schemer.valid?({ 'b' => 2.pow(63) }))
    # float
    assert(schemer.valid?({ 'c' => 2.0 }))
    assert(schemer.valid?({ 'c' => nil }))
    refute(schemer.valid?({ 'c' => 2 }))
    # double
    assert(schemer.valid?({ 'd' => 2.0 }))
    assert(schemer.valid?({ 'd' => nil }))
    refute(schemer.valid?({ 'd' => 2 }))
    # password
    assert(schemer.valid?({ 'e' => 'anything' }))
    assert(schemer.valid?({ 'e' => nil }))
    refute(schemer.valid?({ 'e' => 2 }))
  end

  def test_openapi30_formats
    schema = {
      'properties' => {
        'a' => { 'format' => 'int32' },
        'b' => { 'format' => 'int64' },
        'c' => { 'format' => 'float' },
        'd' => { 'format' => 'double' },
        'e' => { 'format' => 'password' },
        'f' => { 'format' => 'byte' },
        'g' => { 'format' => 'binary' },
        'h' => { 'format' => 'date' },
        'i' => { 'format' => 'date-time' }
      }
    }

    schemer = JSONSchemer.schema(schema, :meta_schema => JSONSchemer.openapi30)

    assert(schemer.valid_schema?)
    # int32
    assert(schemer.valid?({ 'a' => MAX_INT32 }))
    assert(schemer.valid?({ 'a' => MAX_INT32.to_f }))
    assert(schemer.valid?({ 'a' => MAX_INT32.to_s }))
    assert(schemer.valid?({ 'a' => 2.pow(31).to_f }))
    refute(schemer.valid?({ 'a' => 2.pow(31) }))
    # int64
    assert(schemer.valid?({ 'b' => MAX_INT64 }))
    assert(schemer.valid?({ 'b' => MAX_INT64.to_f }))
    assert(schemer.valid?({ 'a' => MAX_INT64.to_s }))
    assert(schemer.valid?({ 'b' => 2.pow(63).to_f }))
    refute(schemer.valid?({ 'b' => 2.pow(63) }))
    # float
    assert(schemer.valid?({ 'c' => 2.0 }))
    assert(schemer.valid?({ 'c' => 2.to_s }))
    refute(schemer.valid?({ 'c' => 2 }))
    # double
    assert(schemer.valid?({ 'd' => 2.0 }))
    assert(schemer.valid?({ 'd' => 2.to_s }))
    refute(schemer.valid?({ 'd' => 2 }))
    # password
    assert(schemer.valid?({ 'e' => 'anything' }))
    assert(schemer.valid?({ 'e' => 2 }))
    # byte
    assert(schemer.valid?({ 'f' => 'IQ==' }))
    assert(schemer.valid?({ 'f' => 123 }))
    refute(schemer.valid?({ 'f' => '!' }))
    # binary
    assert(schemer.valid?({ 'g' => '!'.b }))
    assert(schemer.valid?({ 'g' => 123 }))
    refute(schemer.valid?({ 'g' => '!' }))
    # date
    assert(schemer.valid?({ 'h' => '2001-02-03' }))
    assert(schemer.valid?({ 'h' => 123 }))
    refute(schemer.valid?({ 'h' => '2001-02-03T04:05:06.123456789+07:00' }))
    # date-time
    assert(schemer.valid?({ 'i' => '2001-02-03T04:05:06.123456789+07:00' }))
    assert(schemer.valid?({ 'i' => 123 }))
    refute(schemer.valid?({ 'i' => '2001-02-03' }))
  end

  def test_openapi30_formats_with_type
    schema = {
      'properties' => {
        'a' => { 'type' => 'integer', 'format' => 'int32' },
        'b' => { 'type' => 'integer', 'format' => 'int64' },
        'c' => { 'type' => 'number', 'format' => 'float' },
        'd' => { 'type' => 'number', 'format' => 'double' },
        'e' => { 'type' => 'string', 'format' => 'password' },
        'f' => { 'type' => 'string', 'format' => 'byte' },
        'g' => { 'type' => 'string', 'format' => 'binary' },
        'h' => { 'type' => 'string', 'format' => 'date' },
        'i' => { 'type' => 'string', 'format' => 'date-time' }
      }
    }

    schemer = JSONSchemer.schema(schema, :meta_schema => JSONSchemer.openapi30)

    assert(schemer.valid_schema?)
    # int32
    assert(schemer.valid?({ 'a' => MAX_INT32 }))
    refute(schemer.valid?({ 'a' => MAX_INT32.to_s }))
    refute(schemer.valid?({ 'a' => 2.pow(31) }))
    refute(schemer.valid?({ 'a' => 2.pow(31).to_f }))
    # int64
    assert(schemer.valid?({ 'b' => MAX_INT64 }))
    refute(schemer.valid?({ 'a' => MAX_INT64.to_s }))
    refute(schemer.valid?({ 'b' => 2.pow(63) }))
    refute(schemer.valid?({ 'b' => 2.pow(63).to_f }))
    # float
    assert(schemer.valid?({ 'c' => 2.0 }))
    refute(schemer.valid?({ 'c' => 2 }))
    refute(schemer.valid?({ 'c' => 2.to_s }))
    # double
    assert(schemer.valid?({ 'd' => 2.0 }))
    refute(schemer.valid?({ 'd' => 2 }))
    refute(schemer.valid?({ 'd' => 2.to_s }))
    # password
    assert(schemer.valid?({ 'e' => 'anything' }))
    refute(schemer.valid?({ 'e' => 2 }))
    # byte
    assert(schemer.valid?({ 'f' => 'IQ==' }))
    refute(schemer.valid?({ 'f' => '!' }))
    refute(schemer.valid?({ 'f' => 123 }))
    # binary
    assert(schemer.valid?({ 'g' => '!'.b }))
    refute(schemer.valid?({ 'g' => '!' }))
    refute(schemer.valid?({ 'g' => 123 }))
    # date
    assert(schemer.valid?({ 'h' => '2001-02-03' }))
    refute(schemer.valid?({ 'h' => '2001-02-03T04:05:06.123456789+07:00' }))
    refute(schemer.valid?({ 'h' => 123 }))
    # date-time
    assert(schemer.valid?({ 'i' => '2001-02-03T04:05:06.123456789+07:00' }))
    refute(schemer.valid?({ 'i' => '2001-02-03' }))
    refute(schemer.valid?({ 'i' => 123 }))
  end

  def test_openapi30_nullable_formats
    schema = {
      'properties' => {
        'a' => { 'type' => 'integer', 'format' => 'int32', 'nullable' => true },
        'b' => { 'type' => 'integer', 'format' => 'int64', 'nullable' => true },
        'c' => { 'type' => 'number', 'format' => 'float', 'nullable' => true },
        'd' => { 'type' => 'number', 'format' => 'double', 'nullable' => true },
        'e' => { 'type' => 'string', 'format' => 'password', 'nullable' => true },
        'f' => { 'type' => 'string', 'format' => 'byte', 'nullable' => true },
        'g' => { 'type' => 'string', 'format' => 'binary', 'nullable' => true },
        'h' => { 'type' => 'string', 'format' => 'date', 'nullable' => true },
        'i' => { 'type' => 'string', 'format' => 'date-time', 'nullable' => true }
      }
    }

    schemer = JSONSchemer.schema(schema, :meta_schema => JSONSchemer.openapi30)

    assert(schemer.valid_schema?)
    # int32
    assert(schemer.valid?({ 'a' => MAX_INT32 }))
    assert(schemer.valid?({ 'a' => nil }))
    refute(schemer.valid?({ 'a' => 2.pow(31) }))
    # int64
    assert(schemer.valid?({ 'b' => MAX_INT64 }))
    assert(schemer.valid?({ 'b' => nil }))
    refute(schemer.valid?({ 'b' => 2.pow(63) }))
    # float
    assert(schemer.valid?({ 'c' => 2.0 }))
    assert(schemer.valid?({ 'c' => nil }))
    refute(schemer.valid?({ 'c' => 2 }))
    # double
    assert(schemer.valid?({ 'd' => 2.0 }))
    assert(schemer.valid?({ 'd' => nil }))
    refute(schemer.valid?({ 'd' => 2 }))
    # password
    assert(schemer.valid?({ 'e' => 'anything' }))
    assert(schemer.valid?({ 'e' => nil }))
    refute(schemer.valid?({ 'e' => 2 }))
    # byte
    assert(schemer.valid?({ 'f' => 'IQ==' }))
    assert(schemer.valid?({ 'f' => nil }))
    refute(schemer.valid?({ 'f' => '!' }))
    # binary
    assert(schemer.valid?({ 'g' => '!'.b }))
    assert(schemer.valid?({ 'g' => nil }))
    refute(schemer.valid?({ 'g' => '!' }))
    # date
    assert(schemer.valid?({ 'h' => '2001-02-03' }))
    assert(schemer.valid?({ 'h' => nil }))
    refute(schemer.valid?({ 'h' => '2001-02-03T04:05:06.123456789+07:00' }))
    # date-time
    assert(schemer.valid?({ 'i' => '2001-02-03T04:05:06.123456789+07:00' }))
    assert(schemer.valid?({ 'i' => nil }))
    refute(schemer.valid?({ 'i' => '2001-02-03' }))
  end

  def test_unsupported_openapi_version
    assert_raises(JSONSchemer::UnsupportedOpenAPIVersion) { JSONSchemer.openapi({ 'openapi' => '2.0' }) }
  end

  multi_version_test(:unsupported_json_schema_dialect) do |version|
    assert_raises(JSONSchemer::UnknownRef) { JSONSchemer.openapi({ 'openapi' => version, 'jsonSchemaDialect' => 'unsupported' }) }
  end

  multi_version_test(:openapi_documents) do |version|
    draft4_dialect = JSONSchemer::Draft4::BASE_URI.to_s
    draft202012_dialect = JSONSchemer::Draft202012::BASE_URI.to_s
    base_document = {
      'openapi' => version,
      'info' => {
        'title' => 'test document',
        'version' => '0.0.1'
      }
    }
    draft4_exclusive_maximum = {
      'maximum' => 1,
      'exclusiveMaximum' => true
    }
    draft4_implicit_document = base_document.merge(
      'components' => {
        'schemas' => {
          'draft4_exclusive_maximum' => draft4_exclusive_maximum
        }
      }
    )
    draft4_explicit_document = base_document.merge(
      'components' => {
        'schemas' => {
          'draft4_exclusive_maximum' => draft4_exclusive_maximum.merge(
            '$schema' => draft4_dialect
          )
        }
      }
    )
    draft202012_nested_implicit_document = base_document.merge(
      'components' => {
        'schemas' => {
          'draft202012_exclusive_maximum' => {
            '$schema' => draft202012_dialect,
            'exclusiveMaximum' => 1,
            '$defs' => {
              'draft4_exclusive_maximum' => draft4_exclusive_maximum
            }
          }
        }
      }
    )
    draft202012_nested_explicit_document = base_document.merge(
      'components' => {
        'schemas' => {
          'draft202012_exclusive_maximum' => {
            '$schema' => draft202012_dialect,
            'exclusiveMaximum' => 1,
            '$defs' => {
              'draft4_exclusive_maximum' => draft4_exclusive_maximum.merge(
                '$schema' => draft4_dialect
              )
            }
          }
        }
      }
    )

    refute(JSONSchemer.openapi(draft4_implicit_document).valid?)
    assert_equal(['number', '/properties/exclusiveMaximum'], JSONSchemer.openapi(draft4_implicit_document).validate.first.fetch_values('type', 'schema_pointer'))
    assert(JSONSchemer.openapi(draft4_implicit_document.merge('jsonSchemaDialect' => draft4_dialect)).valid?)
    assert_empty(JSONSchemer.openapi(draft4_implicit_document.merge('jsonSchemaDialect' => draft4_dialect)).validate.to_a)

    assert(JSONSchemer.openapi(draft4_explicit_document).valid?)
    assert_empty(JSONSchemer.openapi(draft4_explicit_document).validate.to_a)
    assert(JSONSchemer.openapi(draft4_explicit_document.merge('jsonSchemaDialect' => draft4_dialect)).valid?)
    assert_empty(JSONSchemer.openapi(draft4_explicit_document.merge('jsonSchemaDialect' => draft4_dialect)).validate.to_a)

    refute(JSONSchemer.openapi(draft4_implicit_document).schema('draft4_exclusive_maximum').valid_schema?)
    assert_raises(ArgumentError) { JSONSchemer.openapi(draft4_implicit_document).schema('draft4_exclusive_maximum').valid?(0) }
    assert_raises(ArgumentError) { JSONSchemer.openapi(draft4_implicit_document).schema('draft4_exclusive_maximum').valid?(1) }

    assert(JSONSchemer.openapi(draft4_implicit_document.merge('jsonSchemaDialect' => draft4_dialect)).schema('draft4_exclusive_maximum').valid_schema?)
    assert(JSONSchemer.openapi(draft4_implicit_document.merge('jsonSchemaDialect' => draft4_dialect)).schema('draft4_exclusive_maximum').valid?(0))
    refute(JSONSchemer.openapi(draft4_implicit_document.merge('jsonSchemaDialect' => draft4_dialect)).schema('draft4_exclusive_maximum').valid?(1))

    assert(JSONSchemer.openapi(draft4_explicit_document).schema('draft4_exclusive_maximum').valid_schema?)
    assert(JSONSchemer.openapi(draft4_explicit_document).schema('draft4_exclusive_maximum').valid?(0))
    refute(JSONSchemer.openapi(draft4_explicit_document).schema('draft4_exclusive_maximum').valid?(1))

    refute(JSONSchemer.openapi(draft202012_nested_implicit_document).valid?)
    assert(JSONSchemer.openapi(draft202012_nested_implicit_document.merge('jsonSchemaDialect' => draft4_dialect)).valid?)

    refute(JSONSchemer.openapi(draft202012_nested_implicit_document).schema('draft202012_exclusive_maximum').valid_schema?)
    assert(JSONSchemer.openapi(draft202012_nested_implicit_document).schema('draft202012_exclusive_maximum').valid?(0))
    refute(JSONSchemer.openapi(draft202012_nested_implicit_document).schema('draft202012_exclusive_maximum').valid?(1))
    refute(JSONSchemer.openapi(draft202012_nested_implicit_document).ref('#/components/schemas/draft202012_exclusive_maximum/$defs/draft4_exclusive_maximum').valid_schema?)
    assert_raises(ArgumentError) { JSONSchemer.openapi(draft202012_nested_implicit_document).ref('#/components/schemas/draft202012_exclusive_maximum/$defs/draft4_exclusive_maximum').valid?(0) }
    assert_raises(ArgumentError) { JSONSchemer.openapi(draft202012_nested_implicit_document).ref('#/components/schemas/draft202012_exclusive_maximum/$defs/draft4_exclusive_maximum').valid?(1) }

    # fixme: meta schema doesn't respect nested $schema
    refute(JSONSchemer.openapi(draft202012_nested_implicit_document.merge('jsonSchemaDialect' => draft4_dialect)).schema('draft202012_exclusive_maximum').valid_schema?)
    assert(JSONSchemer.openapi(draft202012_nested_implicit_document.merge('jsonSchemaDialect' => draft4_dialect)).schema('draft202012_exclusive_maximum').valid?(0))
    refute(JSONSchemer.openapi(draft202012_nested_implicit_document.merge('jsonSchemaDialect' => draft4_dialect)).schema('draft202012_exclusive_maximum').valid?(1))
    assert(JSONSchemer.openapi(draft202012_nested_implicit_document.merge('jsonSchemaDialect' => draft4_dialect)).ref('#/components/schemas/draft202012_exclusive_maximum/$defs/draft4_exclusive_maximum').valid_schema?)
    assert(JSONSchemer.openapi(draft202012_nested_implicit_document.merge('jsonSchemaDialect' => draft4_dialect)).ref('#/components/schemas/draft202012_exclusive_maximum/$defs/draft4_exclusive_maximum').valid?(0))
    refute(JSONSchemer.openapi(draft202012_nested_implicit_document.merge('jsonSchemaDialect' => draft4_dialect)).ref('#/components/schemas/draft202012_exclusive_maximum/$defs/draft4_exclusive_maximum').valid?(1))

    assert(JSONSchemer.openapi(draft202012_nested_explicit_document).valid?)
    assert(JSONSchemer.openapi(draft202012_nested_explicit_document.merge('jsonSchemaDialect' => draft4_dialect)).valid?)

    # fixme: meta schema doesn't respect nested $schema
    refute(JSONSchemer.openapi(draft202012_nested_explicit_document).schema('draft202012_exclusive_maximum').valid_schema?)
    assert(JSONSchemer.openapi(draft202012_nested_explicit_document).schema('draft202012_exclusive_maximum').valid?(0))
    refute(JSONSchemer.openapi(draft202012_nested_explicit_document).schema('draft202012_exclusive_maximum').valid?(1))
    assert(JSONSchemer.openapi(draft202012_nested_explicit_document).ref('#/components/schemas/draft202012_exclusive_maximum/$defs/draft4_exclusive_maximum').valid_schema?)
    assert(JSONSchemer.openapi(draft202012_nested_explicit_document).ref('#/components/schemas/draft202012_exclusive_maximum/$defs/draft4_exclusive_maximum').valid?(0))
    refute(JSONSchemer.openapi(draft202012_nested_explicit_document).ref('#/components/schemas/draft202012_exclusive_maximum/$defs/draft4_exclusive_maximum').valid?(1))

    # fixme: meta schema doesn't respect nested $schema
    refute(JSONSchemer.openapi(draft202012_nested_explicit_document.merge('jsonSchemaDialect' => draft4_dialect)).schema('draft202012_exclusive_maximum').valid_schema?)
    assert(JSONSchemer.openapi(draft202012_nested_explicit_document.merge('jsonSchemaDialect' => draft4_dialect)).schema('draft202012_exclusive_maximum').valid?(0))
    refute(JSONSchemer.openapi(draft202012_nested_explicit_document.merge('jsonSchemaDialect' => draft4_dialect)).schema('draft202012_exclusive_maximum').valid?(1))
    assert(JSONSchemer.openapi(draft202012_nested_explicit_document.merge('jsonSchemaDialect' => draft4_dialect)).ref('#/components/schemas/draft202012_exclusive_maximum/$defs/draft4_exclusive_maximum').valid_schema?)
    assert(JSONSchemer.openapi(draft202012_nested_explicit_document.merge('jsonSchemaDialect' => draft4_dialect)).ref('#/components/schemas/draft202012_exclusive_maximum/$defs/draft4_exclusive_maximum').valid?(0))
    refute(JSONSchemer.openapi(draft202012_nested_explicit_document.merge('jsonSchemaDialect' => draft4_dialect)).ref('#/components/schemas/draft202012_exclusive_maximum/$defs/draft4_exclusive_maximum').valid?(1))
  end

  def test_cross_version_json_schema_dialects
    openapi = {
      'info' => {
        'title' => 'test document',
        'version' => '0.0.1'
      },
      'components' => {
        'schemas' => {
          'valid_31_deprecated_32' => {
            'example' => {}
          },
          'valid_32_invalid_31' => {
            'discriminator' => {
              'propertyName' => 'idk',
              'defaultMapping' => 'idk'
            }
          },
          'invalid_both' => {
            'xml' => {
              'invalid' => true
            }
          }
        }
      }
    }

    def deprecated?(schema)
      schema.validate_schema(:output_format => 'basic').fetch('annotations').any? do
        _1.fetch('keywordLocation') == '/allOf/1/$ref/properties/example/deprecated'
      end
    end

    openapi31 = JSONSchemer.openapi(openapi.merge('openapi' => '3.1.0'))
    assert(openapi31.schema('valid_31_deprecated_32').valid_schema?)
    refute(deprecated?(openapi31.schema('valid_31_deprecated_32')))
    refute(openapi31.schema('valid_32_invalid_31').valid_schema?)
    refute(openapi31.schema('invalid_both').valid_schema?)

    openapi32 = JSONSchemer.openapi(openapi.merge('openapi' => '3.2.0'))
    assert(openapi32.schema('valid_31_deprecated_32').valid_schema?)
    assert(deprecated?(openapi32.schema('valid_31_deprecated_32')))
    assert(openapi32.schema('valid_32_invalid_31').valid_schema?)
    refute(openapi32.schema('invalid_both').valid_schema?)

    openapi31_dialect32 = JSONSchemer.openapi(openapi.merge('openapi' => '3.1.0', 'jsonSchemaDialect' => JSONSchemer::OpenAPI32::BASE_URI.to_s))
    assert(openapi31_dialect32.schema('valid_31_deprecated_32').valid_schema?)
    assert(deprecated?(openapi31_dialect32.schema('valid_31_deprecated_32')))
    assert(openapi31_dialect32.schema('valid_32_invalid_31').valid_schema?)
    refute(openapi31_dialect32.schema('invalid_both').valid_schema?)

    openapi32_dialect31 = JSONSchemer.openapi(openapi.merge('openapi' => '3.2.0', 'jsonSchemaDialect' => JSONSchemer::OpenAPI31::BASE_URI.to_s))
    assert(openapi32_dialect31.schema('valid_31_deprecated_32').valid_schema?)
    refute(deprecated?(openapi32_dialect31.schema('valid_31_deprecated_32')))
    refute(openapi32_dialect31.schema('valid_32_invalid_31').valid_schema?)
    refute(openapi32_dialect31.schema('invalid_both').valid_schema?)
  end

  multi_version_test(:schemas) do |version, meta_schema|
    discriminator_schema = {
      'oneOf' => [
        { '$ref' => '#/components/schemas/foo' },
        { '$ref' => '#/components/schemas/bar' }
      ],
      'discriminator' => {
        'propertyName' => 'type'
      }
    }
    openapi = {
      'openapi' => version,
      'info' => {
        'title' => 'test',
        'version' => '0.0.1'
      },
      'components' => {
        'schemas' => {
          'foo' => true,
          'bar' => true,
          'no_schema' => discriminator_schema,
          'openapi_schema' => discriminator_schema.merge(
            '$schema' => meta_schema.base_uri.to_s,
            '$defs' => {
              'draft202012_schema' => discriminator_schema.merge(
                '$schema' => JSONSchemer::Draft202012::BASE_URI.to_s
              )
            }
          ),
          'draft202012_schema' => discriminator_schema.merge(
            '$schema' => JSONSchemer::Draft202012::BASE_URI.to_s,
            '$defs' => {
              'openapi_schema' => discriminator_schema.merge(
                '$schema' => meta_schema.base_uri.to_s
              )
            }
          )
        }
      }
    }

    document = JSONSchemer.openapi(openapi)

    assert(document.valid?)
    assert(document.schema('no_schema').valid?({ 'type' => 'foo' }))
    assert(document.schema('openapi_schema').valid?({ 'type' => 'foo' }))
    refute(document.schema('draft202012_schema').valid?({ 'type' => 'foo' }))
    refute(document.ref('#/components/schemas/openapi_schema/$defs/draft202012_schema').valid?({ 'type' => 'foo' }))
    assert(document.ref('#/components/schemas/draft202012_schema/$defs/openapi_schema').valid?({ 'type' => 'foo' }))

    document = JSONSchemer.openapi(openapi.merge('jsonSchemaDialect' => JSONSchemer::Draft202012::BASE_URI.to_s))

    assert(document.valid?)
    refute(document.schema('no_schema').valid?({ 'type' => 'foo' }))
    assert(document.schema('openapi_schema').valid?({ 'type' => 'foo' }))
    refute(document.schema('draft202012_schema').valid?({ 'type' => 'foo' }))
    refute(document.ref('#/components/schemas/openapi_schema/$defs/draft202012_schema').valid?({ 'type' => 'foo' }))
    assert(document.ref('#/components/schemas/draft202012_schema/$defs/openapi_schema').valid?({ 'type' => 'foo' }))
  end

  def test_access_mode
    schemer = JSONSchemer.schema({
      'properties' => {
        'read_only_true' => {
          'readOnly' => true
        },
        'read_only_false' => {
          'readOnly' => false
        },
        'write_only_true' => {
          'writeOnly' => true
        },
        'write_only_false' => {
          'writeOnly' => false
        }
      }
    })

    assert(schemer.valid_schema?)

    assert(schemer.valid?({ 'read_only_true' => 1, 'read_only_false' => 2, 'write_only_true' => 3, 'write_only_false' => 4 }))

    assert(schemer.valid?({ 'read_only_true' => 1 }))
    assert(schemer.valid?({ 'read_only_true' => 1 }, :access_mode => 'read'))
    refute(schemer.valid?({ 'read_only_true' => 1 }, :access_mode => 'write'))
    assert_includes(schemer.validate({ 'read_only_true' => 1 }, :access_mode => 'write').first.fetch('error'), 'readOnly')

    assert(schemer.valid?({ 'read_only_false' => 2 }))
    assert(schemer.valid?({ 'read_only_false' => 2 }, :access_mode => 'read'))
    assert(schemer.valid?({ 'read_only_false' => 2 }, :access_mode => 'write'))

    assert(schemer.valid?({ 'write_only_true' => 3 }))
    refute(schemer.valid?({ 'write_only_true' => 3 }, :access_mode => 'read'))
    assert(schemer.valid?({ 'write_only_true' => 3 }, :access_mode => 'write'))
    assert_includes(schemer.validate({ 'write_only_true' => 3 }, :access_mode => 'read').first.fetch('error'), 'writeOnly')

    assert(schemer.valid?({ 'write_only_false' => 4 }))
    assert(schemer.valid?({ 'write_only_false' => 4 }, :access_mode => 'read'))
    assert(schemer.valid?({ 'write_only_false' => 4 }, :access_mode => 'write'))

    schemer = JSONSchemer.schema({
      'required' => ['read_only_true', 'write_only_true'],
      'properties' => {
        'read_only_true' => {
          'readOnly' => true
        },
        'write_only_true' => {
          'writeOnly' => true
        }
      }
    })

    assert(schemer.valid_schema?)

    refute(schemer.valid?({ 'read_only_true' => 1 }))
    assert(schemer.valid?({ 'read_only_true' => 1 }, :access_mode => 'read'))
    refute(schemer.valid?({ 'write_only_true' => 2 }))
    assert(schemer.valid?({ 'write_only_true' => 2 }, :access_mode => 'write'))
  end

  def test_nullable
    schemer = JSONSchemer.openapi({
      'openapi' => '3.0.0',
      'components' => {
        'schemas' => {
          'test' => {
            'type' => 'string',
            'nullable' => true
          }
        }
      }
    }).schema('test')

    assert(schemer.valid_schema?)
    assert(schemer.valid?('1'))
    refute(schemer.valid?(1))
    assert(schemer.valid?(nil))

    schemer = JSONSchemer.openapi({
      'openapi' => '3.0.0',
      'components' => {
        'schemas' => {
          'test' => {
            'type' => 'string',
            'nullable' => false
          }
        }
      }
    }).schema('test')

    assert(schemer.valid_schema?)
    assert(schemer.valid?('1'))
    refute(schemer.valid?(1))
    refute(schemer.valid?(nil))
  end

  def test_openapi30
    openapi = {
      'openapi' => '3.0.0',
      'info' => {
        'title' => 'example',
        'version' => '0.0.1'
      },
      'components' => {
        'schemas' => {
          'test' => {
            'exclusiveMinimum' => true
          }
        }
      }
    }

    document = JSONSchemer.openapi(openapi)
    schemer = document.schema('test')

    assert_equal(['required', { 'missing_keys' => ['paths'] }], document.validate.first.values_at('type', 'details'))
    assert_equal(['dependencies', { 'missing_keys' => ['minimum'] }], schemer.validate_schema.first.values_at('type', 'details'))

    openapi = {
      'openapi' => '3.0.0',
      'info' => {
        'title' => 'example',
        'version' => '0.0.1'
      },
      'paths' => {},
      'components' => {
        'schemas' => {
          'test' => {
            'type' => 'string',
            'nullable' => true,
            'minimum' => 0,
            'exclusiveMinimum' => true
          }
        }
      }
    }

    document = JSONSchemer.openapi(openapi)
    schemer = document.schema('test')

    assert(document.valid?)
    assert(schemer.valid_schema?)
  end

  multi_version_test(:discriminator_unevaluated_properties) do |_version, meta_schema|
    schema = {
      'oneOf' => [
        { '$ref' => '#/definitions/Cat' },
      ],
      'unevaluatedProperties' => false,
      'discriminator' => {
        'propertyName' => 'petType',
        'mapping' => {
          'cat' => '#/definitions/Cat',
        },
      },
      'definitions' => {
        'Cat' => {
          'properties' => {
            'name' => { 'type' => 'string' },
            'petType' => { 'const' => 'cat' },
          },
        },
      },
    }

    valid = { 'petType' => 'cat', 'name' => 'a' }
    invalid = { 'petType' => 'cat', 'uneval' => 'a' }

    assert(JSONSchemer.schema(schema, meta_schema: meta_schema).valid?(valid))
    refute(JSONSchemer.schema(schema, meta_schema: meta_schema).valid?(invalid))

    assert(JSONSchemer.schema(schema, meta_schema: JSONSchemer.openapi30).valid?(valid))
    assert(JSONSchemer.schema(schema, meta_schema: JSONSchemer.openapi30).valid?(invalid))
  end

  def test_openapi32_all_of_discriminator_default_mapping
    openapi = {
      'openapi' => '3.2.0',
      'components' => {
        'schemas' => {
          'Pet' => {
            'discriminator' => {
              'propertyName' => 'petType',
              'defaultMapping' => 'StrictLizard'
            }
          },
          'Lizard' => {
            'allOf' => [
              { '$ref' => '#/components/schemas/Pet' },
              LIZARD_SCHEMA
            ]
          },
          'StrictLizard' => {
            'allOf' => [
              { '$ref' => '#/components/schemas/Pet' },
              STRICT_LIZARD_SCHEMA
            ]
          }
        }
      }
    }

    schemer = JSONSchemer.openapi(openapi).schema('Pet')

    assert(schemer.valid?(LIZARD))
    refute(schemer.valid?(INVALID_LIZARD))
    assert(schemer.valid?({ 'lovesRocks' => true }))
    refute(schemer.valid?({ 'lovesRocks' => 'true' }))
    refute(schemer.valid?({ 'lovesRocks' => true, 'lenient' => true }))
    assert(schemer.valid?({ 'petType' => 'idk', 'lovesRocks' => true }))
    refute(schemer.valid?({ 'petType' => 'idk', 'lovesRocks' => 'true' }))
    refute(schemer.valid?({ 'petType' => 'idk', 'lovesRocks' => true, 'lenient' => true }))
    assert(schemer.valid?({ 'petType' => 'Lizard', 'lovesRocks' => true, 'lenient' => true }))
  end

  def test_openapi32_any_of_discriminator_default_mapping
    openapi = {
      'openapi' => '3.2.0',
      'components' => {
        'schemas' => {
          'MyResponseType' => {
            'anyOf' => [
              { '$ref' => '#/components/schemas/Lizard' },
              { '$ref' => '#/components/schemas/StrictLizard' }
            ],
            'discriminator' => {
              'propertyName' => 'petType',
              'defaultMapping' => 'StrictLizard'
            }
          },
          'Lizard' => LIZARD_SCHEMA,
          'StrictLizard' => STRICT_LIZARD_SCHEMA
        }
      }
    }

    schemer = JSONSchemer.openapi(openapi).schema('MyResponseType')

    assert(schemer.valid?(LIZARD))
    refute(schemer.valid?(INVALID_LIZARD))
    assert(schemer.valid?({ 'lovesRocks' => true }))
    refute(schemer.valid?({ 'lovesRocks' => 'true' }))
    refute(schemer.valid?({ 'lovesRocks' => true, 'lenient' => true }))
    assert(schemer.valid?({ 'petType' => 'idk', 'lovesRocks' => true }))
    refute(schemer.valid?({ 'petType' => 'idk', 'lovesRocks' => 'true' }))
    refute(schemer.valid?({ 'petType' => 'idk', 'lovesRocks' => true, 'lenient' => true }))
    assert(schemer.valid?({ 'petType' => 'Lizard', 'lovesRocks' => true, 'lenient' => true }))
  end

  def test_openapi31_all_of_discriminator_ignores_default_mapping
    openapi = {
      'openapi' => '3.1.0',
      'components' => {
        'schemas' => {
          'Pet' => {
            'discriminator' => {
              'propertyName' => 'petType',
              'defaultMapping' => 'StrictLizard'
            }
          },
          'Lizard' => {
            'allOf' => [
              { '$ref' => '#/components/schemas/Pet' },
              LIZARD_SCHEMA
            ]
          },
          'StrictLizard' => {
            'allOf' => [
              { '$ref' => '#/components/schemas/Pet' },
              STRICT_LIZARD_SCHEMA
            ]
          }
        }
      }
    }

    schemer = JSONSchemer.openapi(openapi).schema('Pet')

    assert(schemer.valid?(LIZARD))
    refute(schemer.valid?(INVALID_LIZARD))
    refute(schemer.valid?({ 'lovesRocks' => true }))
    refute(schemer.valid?({ 'petType' => 'idk', 'lovesRocks' => true }))
    assert(schemer.valid?({ 'petType' => 'Lizard', 'lovesRocks' => true, 'lenient' => true }))
    refute(schemer.valid?({ 'petType' => 'StrictLizard', 'lovesRocks' => true, 'lenient' => true }))
  end

  def test_openapi31_any_of_discriminator_ignores_default_mapping
    openapi = {
      'openapi' => '3.1.0',
      'components' => {
        'schemas' => {
          'MyResponseType' => {
            'anyOf' => [
              { '$ref' => '#/components/schemas/Lizard' },
              { '$ref' => '#/components/schemas/StrictLizard' }
            ],
            'discriminator' => {
              'propertyName' => 'petType',
              'defaultMapping' => 'StrictLizard'
            }
          },
          'Lizard' => LIZARD_SCHEMA,
          'StrictLizard' => STRICT_LIZARD_SCHEMA
        }
      }
    }

    schemer = JSONSchemer.openapi(openapi).schema('MyResponseType')

    assert(schemer.valid?(LIZARD))
    refute(schemer.valid?(INVALID_LIZARD))
    refute(schemer.valid?({ 'lovesRocks' => true }))
    refute(schemer.valid?({ 'petType' => 'idk', 'lovesRocks' => true }))
    assert(schemer.valid?({ 'petType' => 'Lizard', 'lovesRocks' => true, 'lenient' => true }))
    refute(schemer.valid?({ 'petType' => 'StrictLizard', 'lovesRocks' => true, 'lenient' => true }))
  end

  def test_openapi32_self
    # https://swagger.io/specification/v3.2/#appendix-f-examples-of-base-uri-determination-and-reference-resolution
    openapi1 = {
      'openapi' => '3.2.0',
      '$self' => 'https://example.com/api/openapi',
      'info' => '',
      'title' => 'Example API',
      'version' => '1.0',
      'paths' => {
        '/foo' => {
          'get' => {
            'requestBody' => {
              '$ref' => 'shared/foo#/components/requestBodies/Foo'
            }
          }
        }
      }
    }

    openapi2 = {
      'openapi' => '3.2.0',
      '$self' => 'https://example.com/api/shared/foo',
      'info' => '',
      'title' => 'Shared components for all APIs',
      'version' => '1.0',
      'components' => {
        'requestBodies' => {
          'Foo' => {
            'content' => {
              'application/json' => {
                'schema' => {
                  '$ref' => '../schemas/foo'
                }
              }
            }
          }
        },
        'schemas' => {
          'Foo' => {
            '$id' => 'https://example.com/api/schemas/foo',
            'properties' => {
              'bar' => {
                '$ref' => 'bar'
              }
            }
          },
          'Bar' => {
            '$id' => 'https://example.com/api/schemas/bar',
            'type' => 'string'
          }
        }
      }
    }

    refs = {
      URI('https://example.com/api/shared/foo') => openapi2
    }


    document1 = JSONSchemer.openapi(openapi1, :ref_resolver => refs.to_proc)
    path_request_body = document1.ref('#/paths/~1foo/get/requestBody')
    component_request_body = path_request_body.parsed['$ref'].ref_schema
    content_schema = component_request_body.fetch('content').fetch('application/json').fetch('schema').parsed_schema

    assert(content_schema.valid?({ 'bar' => '1' }))
    refute(content_schema.valid?({ 'bar' => 1 }))
  end
end
