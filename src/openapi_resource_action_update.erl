-module(openapi_resource_action_update).

-export([encode/1]).

-export_type([openapi_resource_action_update/0]).

-type openapi_resource_action_update() ::
    #{
        'name' => binary(),
        'description' => binary()
    }.

-spec encode(openapi_resource_action_update()) -> map().
encode(#{} = Value) ->
    maps:with(['name', 'description'], Value).
