-module(openapi_organization_create).

-export([encode/1]).

-export_type([openapi_organization_create/0]).

-type openapi_organization_create() ::
    #{
        'key' := binary(),
        'name' := binary(),
        'settings' => map()
    }.

-spec encode(openapi_organization_create()) -> map().
encode(#{'key' := _, 'name' := _} = Value) ->
    maps:with(['key', 'name', 'settings'], Value).
