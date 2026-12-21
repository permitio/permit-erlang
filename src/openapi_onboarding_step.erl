-module(openapi_onboarding_step).

-export([encode/1]).

-export_type([openapi_onboarding_step/0]).

-type openapi_onboarding_step() :: map().

-spec encode(map()) -> map().
encode(Value) when is_map(Value) -> Value.
