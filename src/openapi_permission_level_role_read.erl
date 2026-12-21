-module(openapi_permission_level_role_read).

-export([encode/1]).

-export_type([openapi_permission_level_role_read/0]).

-type openapi_permission_level_role_read() ::
    #{
        'id' := binary(),
        'key' := binary(),
        'name' := binary()
    }.

-spec encode(openapi_permission_level_role_read()) -> map().
encode(#{'id' := _, 'key' := _, 'name' := _} = Value) ->
    maps:with(['id', 'key', 'name'], Value).
