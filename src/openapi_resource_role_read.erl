-module(openapi_resource_role_read).

-export([encode/1]).

-export_type([openapi_resource_role_read/0]).

-type openapi_resource_role_read() ::
    #{
        'name' := binary(),
        'description' => binary(),
        'permissions' => list(),
        'extends' => list(),
        'key' := binary(),
        'id' := binary(),
        'organization_id' := binary(),
        'project_id' := binary(),
        'environment_id' := binary(),
        'resource_id' := binary(),
        'created_at' := binary(),
        'updated_at' := binary()
    }.

-spec encode(openapi_resource_role_read()) -> map().
encode(
    #{
        'name' := _,
        'key' := _,
        'id' := _,
        'organization_id' := _,
        'project_id' := _,
        'environment_id' := _,
        'resource_id' := _,
        'created_at' := _,
        'updated_at' := _
    } = Value
) ->
    maps:with(
        [
            'name',
            'description',
            'permissions',
            'extends',
            'key',
            'id',
            'organization_id',
            'project_id',
            'environment_id',
            'resource_id',
            'created_at',
            'updated_at'
        ],
        Value
    ).
