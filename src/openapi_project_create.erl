-module(openapi_project_create).

-export([encode/1]).

-export_type([openapi_project_create/0]).

-type openapi_project_create() ::
    #{
        'key' := binary(),
        'urn_namespace' => binary(),
        'name' := binary(),
        'description' => binary(),
        'settings' => map(),
        'active_policy_repo_id' => binary()
    }.

-spec encode(openapi_project_create()) -> map().
encode(#{'key' := _, 'name' := _} = Value) ->
    maps:with(
        ['key', 'urn_namespace', 'name', 'description', 'settings', 'active_policy_repo_id'],
        Value
    ).
