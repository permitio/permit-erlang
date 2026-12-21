-module(openapi_detailed_audit_log).

-export([encode/1]).

-export_type([openapi_detailed_audit_log/0]).

-type openapi_detailed_audit_log() ::
    #{
        'id' := binary(),
        'raw_data' := openapi_raw_data:openapi_raw_data(),
        'input' => term(),
        'result' => term(),
        'context' => term(),
        'action' := binary(),
        'timestamp' := binary(),
        'query' := binary(),
        'user_key' => binary(),
        'user_email' => binary(),
        'user_name' => binary(),
        'resource_type' => binary(),
        'tenant' => binary(),
        'decision' => boolean(),
        'reason' => binary(),
        'pdp_config_id' := binary(),
        'env_id' := binary(),
        'project_id' := binary(),
        'org_id' := binary(),
        'objects' := openapi_audit_log_objects:openapi_audit_log_objects()
    }.

-spec encode(openapi_detailed_audit_log()) -> map().
encode(
    #{
        'id' := _,
        'raw_data' := _,
        'action' := _,
        'timestamp' := _,
        'query' := _,
        'pdp_config_id' := _,
        'env_id' := _,
        'project_id' := _,
        'org_id' := _,
        'objects' := _
    } = Value
) ->
    maps:with(
        [
            'id',
            'raw_data',
            'input',
            'result',
            'context',
            'action',
            'timestamp',
            'query',
            'user_key',
            'user_email',
            'user_name',
            'resource_type',
            'tenant',
            'decision',
            'reason',
            'pdp_config_id',
            'env_id',
            'project_id',
            'org_id',
            'objects'
        ],
        Value
    ).
