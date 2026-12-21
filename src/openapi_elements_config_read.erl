-module(openapi_elements_config_read).

-export([encode/1]).

-export_type([openapi_elements_config_read/0]).

-type openapi_elements_config_read() ::
    #{
        'key' := binary(),
        'id' := binary(),
        'organization_id' := binary(),
        'project_id' := binary(),
        'environment_id' := binary(),
        'created_at' := binary(),
        'updated_at' := binary(),
        'is_active' := boolean(),
        'name' := binary(),
        'elements_type' := openapi_elements_type:openapi_elements_type(),
        'settings' := map(),
        'roles_to_levels' := map(),
        'webhook' => openapi_webhook_read:openapi_webhook_read()
    }.

-spec encode(openapi_elements_config_read()) -> map().
encode(
    #{
        'key' := _,
        'id' := _,
        'organization_id' := _,
        'project_id' := _,
        'environment_id' := _,
        'created_at' := _,
        'updated_at' := _,
        'is_active' := _,
        'name' := _,
        'elements_type' := _,
        'settings' := _,
        'roles_to_levels' := _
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
            'is_active',
            'name',
            'elements_type',
            'settings',
            'roles_to_levels',
            'webhook'
        ],
        Value
    ).
