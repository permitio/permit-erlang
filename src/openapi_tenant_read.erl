-module(openapi_tenant_read).

-export([encode/1]).

-export_type([openapi_tenant_read/0]).

-type openapi_tenant_read() ::
    #{
        'key' := binary(),
        'id' := binary(),
        'organization_id' := binary(),
        'project_id' := binary(),
        'environment_id' := binary(),
        'created_at' := binary(),
        'updated_at' := binary(),
        'last_action_at' := binary(),
        'name' := binary(),
        'description' => binary(),
        'attributes' => map()
    }.

-spec encode(openapi_tenant_read()) -> map().
encode(
    #{
        'key' := _,
        'id' := _,
        'organization_id' := _,
        'project_id' := _,
        'environment_id' := _,
        'created_at' := _,
        'updated_at' := _,
        'last_action_at' := _,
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
            'last_action_at',
            'name',
            'description',
            'attributes'
        ],
        Value
    ).
