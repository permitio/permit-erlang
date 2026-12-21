-module(openapi_user_role_remove).

-export([encode/1]).

-export_type([openapi_user_role_remove/0]).

-type openapi_user_role_remove() ::
    #{
        'role' := binary(),
        'tenant' := binary()
    }.

-spec encode(openapi_user_role_remove()) -> map().
encode(#{'role' := _, 'tenant' := _} = Value) ->
    maps:with(['role', 'tenant'], Value).
