-module(openapi_organization_read_with_api_key).

-export([encode/1]).

-export_type([openapi_organization_read_with_api_key/0]).

-type openapi_organization_read_with_api_key() ::
    #{
        'key' := binary(),
        'id' := binary(),
        'created_at' := binary(),
        'updated_at' := binary(),
        'name' := binary(),
        'settings' => map(),
        'api_key_id' => binary(),
        'api_key_secret' => binary()
    }.

-spec encode(openapi_organization_read_with_api_key()) -> map().
encode(#{'key' := _, 'id' := _, 'created_at' := _, 'updated_at' := _, 'name' := _} = Value) ->
    maps:with(
        [
            'key',
            'id',
            'created_at',
            'updated_at',
            'name',
            'settings',
            'api_key_id',
            'api_key_secret'
        ],
        Value
    ).
