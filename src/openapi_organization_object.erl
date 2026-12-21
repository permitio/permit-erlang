-module(openapi_organization_object).

-export([encode/1]).

-export_type([openapi_organization_object/0]).

-type openapi_organization_object() ::
    #{
        'id' := binary(),
        'key' := binary(),
        'name' => binary(),
        'created_at' := binary(),
        'updated_at' := binary()
    }.

-spec encode(openapi_organization_object()) -> map().
encode(#{'id' := _, 'key' := _, 'created_at' := _, 'updated_at' := _} = Value) ->
    maps:with(['id', 'key', 'name', 'created_at', 'updated_at'], Value).
