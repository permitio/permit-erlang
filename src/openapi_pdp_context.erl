-module(openapi_pdp_context).

-export([encode/1]).

-export_type([openapi_pdp_context/0]).

-type openapi_pdp_context() ::
    #{
        'customer_id' := binary(),
        'client_id' := binary(),
        'backend_tier' := binary(),
        'component' => binary()
    }.

-spec encode(openapi_pdp_context()) -> map().
encode(#{'customer_id' := _, 'client_id' := _, 'backend_tier' := _} = Value) ->
    maps:with(['customer_id', 'client_id', 'backend_tier', 'component'], Value).
