-module(openapi_condition_set_update).

-export([encode/1]).

-export_type([openapi_condition_set_update/0]).

-type openapi_condition_set_update() ::
    #{
        'name' => binary(),
        'description' => binary(),
        'conditions' => map()
    }.

-spec encode(openapi_condition_set_update()) -> map().
encode(#{} = Value) ->
    maps:with(['name', 'description', 'conditions'], Value).
