-module(openapi_tenant_update).

-export([encode/1]).

-export_type([openapi_tenant_update/0]).

-type openapi_tenant_update() ::
    #{
        'name' => binary(),
        'description' => binary(),
        'attributes' => map()
    }.

-spec encode(openapi_tenant_update()) -> map().
encode(#{} = Value) ->
    maps:with(['name', 'description', 'attributes'], Value).
