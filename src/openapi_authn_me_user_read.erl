-module(openapi_authn_me_user_read).

-export([encode/1]).

-export_type([openapi_authn_me_user_read/0]).

-type openapi_authn_me_user_read() ::
    #{
        'actor_type' => binary(),
        'id' := binary(),
        'key' := binary(),
        'org_id' := binary(),
        'project_id' := binary(),
        'env_id' := binary(),
        'tenant_id' := binary(),
        'email' := binary(),
        'name' => binary(),
        'given_name' => binary(),
        'family_name' => binary(),
        'picture' => binary(),
        'is_onboarding' => boolean(),
        'onboarding_step' => binary()
    }.

-spec encode(openapi_authn_me_user_read()) -> map().
encode(
    #{
        'id' := _,
        'key' := _,
        'org_id' := _,
        'project_id' := _,
        'env_id' := _,
        'tenant_id' := _,
        'email' := _
    } = Value
) ->
    maps:with(
        [
            'actor_type',
            'id',
            'key',
            'org_id',
            'project_id',
            'env_id',
            'tenant_id',
            'email',
            'name',
            'given_name',
            'family_name',
            'picture',
            'is_onboarding',
            'onboarding_step'
        ],
        Value
    ).
