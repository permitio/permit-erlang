-module(openapi_authn_me_api_key_read).

-export([encode/1]).

-export_type([openapi_authn_me_api_key_read/0]).

-type openapi_authn_me_api_key_read() ::
    #{
        'actor_type' => binary(),
        'id' := binary(),
        'object_type' := openapi_member_access_obj:openapi_member_access_obj(),
        'owner_type' := openapi_api_key_owner_type:openapi_api_key_owner_type(),
        'org_id' := binary(),
        'project_id' => binary(),
        'env_id' => binary()
    }.

-spec encode(openapi_authn_me_api_key_read()) -> map().
encode(#{'id' := _, 'object_type' := _, 'owner_type' := _, 'org_id' := _} = Value) ->
    maps:with(
        ['actor_type', 'id', 'object_type', 'owner_type', 'org_id', 'project_id', 'env_id'],
        Value
    ).
