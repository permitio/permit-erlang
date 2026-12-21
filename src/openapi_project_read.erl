-module(openapi_project_read).

-export([encode/1]).

-export_type([openapi_project_read/0]).

-type openapi_project_read() ::
    #{
        'key' := binary(),
        'urn_namespace' => binary(),
        'id' := binary(),
        'organization_id' := binary(),
        'created_at' := binary(),
        'updated_at' := binary(),
        'name' := binary(),
        'description' => binary(),
        'settings' => map(),
        'active_policy_repo_id' => binary()
    }.

-spec encode(openapi_project_read()) -> map().
encode(
    #{
        'key' := _,
        'id' := _,
        'organization_id' := _,
        'created_at' := _,
        'updated_at' := _,
        'name' := _
    } = Value
) ->
    maps:with(
        [
            'key',
            'urn_namespace',
            'id',
            'organization_id',
            'created_at',
            'updated_at',
            'name',
            'description',
            'settings',
            'active_policy_repo_id'
        ],
        Value
    ).
