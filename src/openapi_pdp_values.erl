-module(openapi_pdp_values).

-export([encode/1]).

-export_type([openapi_pdp_values/0]).

-type openapi_pdp_values() ::
    #{
        'BACKEND_SERVICE_URL' := binary(),
        'OPA_DECISION_LOG_INGRESS_ROUTE' := binary(),
        'OPA_DECISION_LOG_INGRESS_BACKEND_TIER_URL' := binary()
    }.

-spec encode(openapi_pdp_values()) -> map().
encode(
    #{
        'BACKEND_SERVICE_URL' := _,
        'OPA_DECISION_LOG_INGRESS_ROUTE' := _,
        'OPA_DECISION_LOG_INGRESS_BACKEND_TIER_URL' := _
    } = Value
) ->
    maps:with(
        [
            'BACKEND_SERVICE_URL',
            'OPA_DECISION_LOG_INGRESS_ROUTE',
            'OPA_DECISION_LOG_INGRESS_BACKEND_TIER_URL'
        ],
        Value
    ).
