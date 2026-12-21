-module(openapi_user_role).

-export([encode/1]).

-export_type([openapi_user_role/0]).

-type openapi_user_role() ::
    #{
        'role' := binary(),
        'tenant' := binary()
    }.

-spec encode(openapi_user_role()) -> map().
encode(#{'role' := _, 'tenant' := _} = Value) ->
    maps:with(['role', 'tenant'], Value).
