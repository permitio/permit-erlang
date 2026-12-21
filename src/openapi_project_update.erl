-module(openapi_project_update).

-export([encode/1]).

-export_type([openapi_project_update/0]).

-type openapi_project_update() ::
    #{
        'name' => binary(),
        'description' => binary(),
        'settings' => map(),
        'active_policy_repo_id' => binary()
    }.

-spec encode(openapi_project_update()) -> map().
encode(#{} = Value) ->
    maps:with(['name', 'description', 'settings', 'active_policy_repo_id'], Value).
