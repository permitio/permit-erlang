-module(openapi_resource_attribute_read).

-export([encode/1]).

-export_type([openapi_resource_attribute_read/0]).

-type openapi_resource_attribute_read() ::
    #{
        'type' := openapi_attribute_type:openapi_attribute_type(),
        'description' => binary(),
        'key' := binary(),
        'id' := binary(),
        'resource_id' := binary(),
        'resource_key' := binary(),
        'organization_id' := binary(),
        'project_id' := binary(),
        'environment_id' := binary(),
        'created_at' := binary(),
        'updated_at' := binary()
    }.

-spec encode(openapi_resource_attribute_read()) -> map().
encode(
    #{
        'type' := _,
        'key' := _,
        'id' := _,
        'resource_id' := _,
        'resource_key' := _,
        'organization_id' := _,
        'project_id' := _,
        'environment_id' := _,
        'created_at' := _,
        'updated_at' := _
    } = Value
) ->
    maps:with(
        [
            'type',
            'description',
            'key',
            'id',
            'resource_id',
            'resource_key',
            'organization_id',
            'project_id',
            'environment_id',
            'created_at',
            'updated_at'
        ],
        Value
    ).
