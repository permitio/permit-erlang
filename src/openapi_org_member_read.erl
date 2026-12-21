-module(openapi_org_member_read).

-export([encode/1]).

-export_type([openapi_org_member_read/0]).

-type openapi_org_member_read() ::
    #{
        'id' := binary(),
        'email' := binary(),
        'email_verified' := boolean(),
        'name' => binary(),
        'given_name' => binary(),
        'family_name' => binary(),
        'picture' => binary(),
        'is_superuser' := boolean(),
        'is_onboarding' := boolean(),
        'onboarding_step' := openapi_onboarding_step:openapi_onboarding_step(),
        'created_at' := binary(),
        'last_login' => binary(),
        'last_ip' => binary(),
        'logins_count' => integer(),
        'identities' := list(),
        'settings' := map()
    }.

-spec encode(openapi_org_member_read()) -> map().
encode(
    #{
        'id' := _,
        'email' := _,
        'email_verified' := _,
        'is_superuser' := _,
        'is_onboarding' := _,
        'onboarding_step' := _,
        'created_at' := _,
        'identities' := _,
        'settings' := _
    } = Value
) ->
    maps:with(
        [
            'id',
            'email',
            'email_verified',
            'name',
            'given_name',
            'family_name',
            'picture',
            'is_superuser',
            'is_onboarding',
            'onboarding_step',
            'created_at',
            'last_login',
            'last_ip',
            'logins_count',
            'identities',
            'settings'
        ],
        Value
    ).
