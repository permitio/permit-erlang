-module(openapi_resource_replace).

-export([encode/1]).

-export_type([openapi_resource_replace/0]).

-type openapi_resource_replace() ::
    #{
        'name' := binary(),
        'urn' => binary(),
        'description' => binary(),
        'actions' := map(),
        'attributes' => map()
    }.

-spec encode(openapi_resource_replace()) -> map().
encode(#{'name' := _, 'actions' := _} = Value) ->
    maps:with(['name', 'urn', 'description', 'actions', 'attributes'], Value).
