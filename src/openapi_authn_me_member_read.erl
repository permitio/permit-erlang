-module(openapi_authn_me_member_read).

-export([encode/1]).

-export_type([openapi_authn_me_member_read/0]).

-type openapi_authn_me_member_read() ::
    #{
        'actor_type' => binary(),
        'id' := binary(),
        'email' := binary(),
        'name' => binary(),
        'given_name' => binary(),
        'family_name' => binary(),
        'picture' => binary(),
        'is_onboarding' := boolean(),
        'onboarding_step' := openapi_onboarding_step:openapi_onboarding_step()
    }.

-spec encode(openapi_authn_me_member_read()) -> map().
encode(#{'id' := _, 'email' := _, 'is_onboarding' := _, 'onboarding_step' := _} = Value) ->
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
            'onboarding_step'
        ],
        Value
    ).
