-module(openapi_environment_update).

-export([encode/1]).

-export_type([openapi_environment_update/0]).

-type openapi_environment_update() ::
    #{
        'name' => binary(),
        'description' => binary(),
        'custom_branch_name' => binary()
    }.

-spec encode(openapi_environment_update()) -> map().
encode(#{} = Value) ->
    maps:with(['name', 'description', 'custom_branch_name'], Value).
