-module(openapi_environment_create).

-export([encode/1]).

-export_type([openapi_environment_create/0]).

-type openapi_environment_create() ::
    #{
        'key' := binary(),
        'name' := binary(),
        'description' => binary(),
        'custom_branch_name' => binary()
    }.

-spec encode(openapi_environment_create()) -> map().
encode(#{'key' := _, 'name' := _} = Value) ->
    maps:with(['key', 'name', 'description', 'custom_branch_name'], Value).
