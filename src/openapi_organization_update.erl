-module(openapi_organization_update).

-export([encode/1]).

-export_type([openapi_organization_update/0]).

-type openapi_organization_update() ::
    #{
        'name' => binary(),
        'settings' => map()
    }.

-spec encode(openapi_organization_update()) -> map().
encode(#{} = Value) ->
    maps:with(['name', 'settings'], Value).
