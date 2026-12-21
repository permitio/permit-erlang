-module(openapi_elements_role_read).

-export([encode/1]).

-export_type([openapi_elements_role_read/0]).

-type openapi_elements_role_read() ::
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
        'created_at' := binary(),
        'updated_at' := binary(),
        'permission_level' := openapi_elements_permission_level:openapi_elements_permission_level()
    }.

-spec encode(openapi_elements_role_read()) -> map().
encode(
    #{
        'name' := _,
        'key' := _,
        'id' := _,
        'organization_id' := _,
        'project_id' := _,
        'environment_id' := _,
        'created_at' := _,
        'updated_at' := _,
        'permission_level' := _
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
            'created_at',
            'updated_at',
            'permission_level'
        ],
        Value
    ).
