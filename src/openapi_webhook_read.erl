-module(openapi_webhook_read).

-export([encode/1]).

-export_type([openapi_webhook_read/0]).

-type openapi_webhook_read() ::
    #{
        'id' := binary(),
        'organization_id' := binary(),
        'project_id' := binary(),
        'environment_id' := binary(),
        'created_at' := binary(),
        'updated_at' := binary(),
        'url' := binary()
    }.

-spec encode(openapi_webhook_read()) -> map().
encode(
    #{
        'id' := _,
        'organization_id' := _,
        'project_id' := _,
        'environment_id' := _,
        'created_at' := _,
        'updated_at' := _,
        'url' := _
    } = Value
) ->
    maps:with(
        [
            'id',
            'organization_id',
            'project_id',
            'environment_id',
            'created_at',
            'updated_at',
            'url'
        ],
        Value
    ).
