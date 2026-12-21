-module(openapi_org_member_update).

-export([encode/1]).

-export_type([openapi_org_member_update/0]).

-type openapi_org_member_update() ::
    #{
        'settings' => map(),
        'onboarding_step' => openapi_onboarding_step:openapi_onboarding_step()
    }.

-spec encode(openapi_org_member_update()) -> map().
encode(#{} = Value) ->
    maps:with(['settings', 'onboarding_step'], Value).
