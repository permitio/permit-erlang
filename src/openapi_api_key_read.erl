-module(openapi_api_key_read).

-export([encode/1]).

-export_type([openapi_api_key_read/0]).

-type openapi_api_key_read() ::
    #{
        'organization_id' := binary(),
        'project_id' => binary(),
        'environment_id' => binary(),
        'object_type' => openapi_member_access_obj:openapi_member_access_obj(),
        'access_level' => openapi_member_access_level:openapi_member_access_level(),
        'owner_type' := openapi_api_key_owner_type:openapi_api_key_owner_type(),
        'id' := binary(),
        'secret' => binary(),
        'created_at' := binary(),
        'created_by_member' => openapi_org_member_read:openapi_org_member_read(),
        'last_used_at' => binary()
    }.

-spec encode(openapi_api_key_read()) -> map().
encode(#{'organization_id' := _, 'owner_type' := _, 'id' := _, 'created_at' := _} = Value) ->
    maps:with(
        [
            'organization_id',
            'project_id',
            'environment_id',
            'object_type',
            'access_level',
            'owner_type',
            'id',
            'secret',
            'created_at',
            'created_by_member',
            'last_used_at'
        ],
        Value
    ).
