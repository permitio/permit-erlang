-module(openapi_resource_read).

-export([encode/1]).

-export_type([openapi_resource_read/0]).

-type openapi_resource_read() ::
    #{
        'key' := binary(),
        'id' := binary(),
        'organization_id' := binary(),
        'project_id' := binary(),
        'environment_id' := binary(),
        'created_at' := binary(),
        'updated_at' := binary(),
        'name' := binary(),
        'urn' => binary(),
        'description' => binary(),
        'actions' => map(),
        'attributes' => map()
    }.

-spec encode(openapi_resource_read()) -> map().
encode(
    #{
        'key' := _,
        'id' := _,
        'organization_id' := _,
        'project_id' := _,
        'environment_id' := _,
        'created_at' := _,
        'updated_at' := _,
        'name' := _
    } = Value
) ->
    maps:with(
        [
            'key',
            'id',
            'organization_id',
            'project_id',
            'environment_id',
            'created_at',
            'updated_at',
            'name',
            'urn',
            'description',
            'actions',
            'attributes'
        ],
        Value
    ).
