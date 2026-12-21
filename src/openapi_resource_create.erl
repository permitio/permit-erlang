-module(openapi_resource_create).

-export([encode/1]).

-export_type([openapi_resource_create/0]).

-type openapi_resource_create() ::
    #{
        'key' := binary(),
        'name' := binary(),
        'urn' => binary(),
        'description' => binary(),
        'actions' := map(),
        'attributes' => map()
    }.

-spec encode(openapi_resource_create()) -> map().
encode(#{'key' := _, 'name' := _, 'actions' := _} = Value) ->
    maps:with(['key', 'name', 'urn', 'description', 'actions', 'attributes'], Value).
