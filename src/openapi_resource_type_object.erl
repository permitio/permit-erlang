-module(openapi_resource_type_object).

-export([encode/1]).

-export_type([openapi_resource_type_object/0]).

-type openapi_resource_type_object() ::
    #{
        'id' := binary(),
        'key' := binary(),
        'name' => binary(),
        'attributes' => list(),
        'created_at' := binary(),
        'updated_at' := binary()
    }.

-spec encode(openapi_resource_type_object()) -> map().
encode(#{'id' := _, 'key' := _, 'created_at' := _, 'updated_at' := _} = Value) ->
    maps:with(['id', 'key', 'name', 'attributes', 'created_at', 'updated_at'], Value).
