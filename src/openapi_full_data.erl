-module(openapi_full_data).

-export([encode/1]).

-export_type([openapi_full_data/0]).

-type openapi_full_data() ::
    #{
        'users' := map(),
        'roles' := map(),
        'condition_set_rules' := map()
    }.

-spec encode(openapi_full_data()) -> map().
encode(#{'users' := _, 'roles' := _, 'condition_set_rules' := _} = Value) ->
    maps:with(['users', 'roles', 'condition_set_rules'], Value).
