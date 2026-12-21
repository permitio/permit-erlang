-module(openapi_statistics).

-export([encode/1]).

-export_type([openapi_statistics/0]).

-type openapi_statistics() ::
    #{
        'roles' := integer(),
        'users' := integer(),
        'policies' := integer(),
        'resources' := integer(),
        'tenants' := integer(),
        'has_decision_logs' := boolean()
    }.

-spec encode(openapi_statistics()) -> map().
encode(
    #{
        'roles' := _,
        'users' := _,
        'policies' := _,
        'resources' := _,
        'tenants' := _,
        'has_decision_logs' := _
    } = Value
) ->
    maps:with(
        ['roles', 'users', 'policies', 'resources', 'tenants', 'has_decision_logs'], Value
    ).
