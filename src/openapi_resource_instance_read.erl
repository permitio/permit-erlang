-module(openapi_resource_instance_read).

-export([encode/1]).

-export_type([openapi_resource_instance_read/0]).

-type openapi_resource_instance_read() ::
    #{
        'key' := binary(),
        'tenant' => binary(),
        'resource' := binary(),
        'id' := binary(),
        'organization_id' := binary(),
        'project_id' := binary(),
        'environment_id' := binary(),
        'created_at' := binary(),
        'updated_at' := binary(),
        'resource_id' := binary(),
        'tenant_id' => binary(),
        'attributes' => map()
    }.

-spec encode(openapi_resource_instance_read()) -> map().
encode(
    #{
        'key' := _,
        'resource' := _,
        'id' := _,
        'organization_id' := _,
        'project_id' := _,
        'environment_id' := _,
        'created_at' := _,
        'updated_at' := _,
        'resource_id' := _
    } = Value
) ->
    maps:with(
        [
            'key',
            'tenant',
            'resource',
            'id',
            'organization_id',
            'project_id',
            'environment_id',
            'created_at',
            'updated_at',
            'resource_id',
            'tenant_id',
            'attributes'
        ],
        Value
    ).
