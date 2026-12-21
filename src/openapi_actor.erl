-module(openapi_actor).

-export([encode/1]).

-export_type([openapi_actor/0]).

-type openapi_actor() ::
    #{
        'actor_type' => binary(),
        'id' := binary(),
        'email' := binary(),
        'name' => binary(),
        'given_name' => binary(),
        'family_name' => binary(),
        'picture' => binary(),
        'is_onboarding' := boolean(),
        'onboarding_step' := binary(),
        'key' := binary(),
        'org_id' := binary(),
        'project_id' := binary(),
        'env_id' := binary(),
        'tenant_id' := binary(),
        'object_type' := openapi_member_access_obj:openapi_member_access_obj(),
        'owner_type' := openapi_api_key_owner_type:openapi_api_key_owner_type()
    }.

-spec encode(openapi_actor()) -> map().
encode(
    #{
        'id' := _,
        'email' := _,
        'is_onboarding' := _,
        'onboarding_step' := _,
        'key' := _,
        'org_id' := _,
        'project_id' := _,
        'env_id' := _,
        'tenant_id' := _,
        'object_type' := _,
        'owner_type' := _
    } = Value
) ->
    maps:with(
        [
            'actor_type',
            'id',
            'email',
            'name',
            'given_name',
            'family_name',
            'picture',
            'is_onboarding',
            'onboarding_step',
            'key',
            'org_id',
            'project_id',
            'env_id',
            'tenant_id',
            'object_type',
            'owner_type'
        ],
        Value
    ).
