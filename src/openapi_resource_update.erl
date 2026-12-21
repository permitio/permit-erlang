-module(openapi_resource_update).

-export([encode/1]).

-export_type([openapi_resource_update/0]).

-type openapi_resource_update() ::
    #{
        'name' => binary(),
        'urn' => binary(),
        'description' => binary(),
        'actions' => map(),
        'attributes' => map()
    }.

-spec encode(openapi_resource_update()) -> map().
encode(#{} = Value) ->
    maps:with(['name', 'urn', 'description', 'actions', 'attributes'], Value).
