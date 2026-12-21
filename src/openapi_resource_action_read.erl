-module(openapi_resource_action_read).

-export([encode/1]).

-export_type([openapi_resource_action_read/0]).

-type openapi_resource_action_read() ::
    #{
        'name' := binary(),
        'description' => binary(),
        'key' := binary(),
        'id' := binary(),
        'permission_name' := binary(),
        'organization_id' := binary(),
        'project_id' := binary(),
        'environment_id' := binary(),
        'resource_id' := binary(),
        'created_at' := binary(),
        'updated_at' := binary()
    }.

-spec encode(openapi_resource_action_read()) -> map().
encode(
    #{
        'name' := _,
        'key' := _,
        'id' := _,
        'permission_name' := _,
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
            'key',
            'id',
            'permission_name',
            'organization_id',
            'project_id',
            'environment_id',
            'resource_id',
            'created_at',
            'updated_at'
        ],
        Value
    ).
