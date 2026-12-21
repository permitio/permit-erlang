-module(openapi_resource_action_create).

-export([encode/1]).

-export_type([openapi_resource_action_create/0]).

-type openapi_resource_action_create() ::
    #{
        'key' := binary(),
        'name' := binary(),
        'description' => binary()
    }.

-spec encode(openapi_resource_action_create()) -> map().
encode(#{'key' := _, 'name' := _} = Value) ->
    maps:with(['key', 'name', 'description'], Value).
