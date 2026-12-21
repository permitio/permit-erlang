-module(openapi_organization_read).

-export([encode/1]).

-export_type([openapi_organization_read/0]).

-type openapi_organization_read() ::
    #{
        'key' := binary(),
        'id' := binary(),
        'created_at' := binary(),
        'updated_at' := binary(),
        'name' := binary(),
        'settings' => map()
    }.

-spec encode(openapi_organization_read()) -> map().
encode(#{'key' := _, 'id' := _, 'created_at' := _, 'updated_at' := _, 'name' := _} = Value) ->
    maps:with(['key', 'id', 'created_at', 'updated_at', 'name', 'settings'], Value).
