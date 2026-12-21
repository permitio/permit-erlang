-module(openapi_api_key_create).

-export([encode/1]).

-export_type([openapi_api_key_create/0]).

-type openapi_api_key_create() ::
    #{
        'organization_id' := binary(),
        'project_id' => binary(),
        'environment_id' => binary(),
        'object_type' => openapi_member_access_obj:openapi_member_access_obj(),
        'access_level' => openapi_member_access_level:openapi_member_access_level(),
        'owner_type' => openapi_api_key_owner_type:openapi_api_key_owner_type()
    }.

-spec encode(openapi_api_key_create()) -> map().
encode(#{'organization_id' := _} = Value) ->
    maps:with(
        [
            'organization_id',
            'project_id',
            'environment_id',
            'object_type',
            'access_level',
            'owner_type'
        ],
        Value
    ).
