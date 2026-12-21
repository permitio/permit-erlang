-module(openapi_role_assignment_remove).

-export([encode/1]).

-export_type([openapi_role_assignment_remove/0]).

-type openapi_role_assignment_remove() ::
    #{
        'role' := binary(),
        'tenant' := binary(),
        'user' := binary()
    }.

-spec encode(openapi_role_assignment_remove()) -> map().
encode(#{'role' := _, 'tenant' := _, 'user' := _} = Value) ->
    maps:with(['role', 'tenant', 'user'], Value).
