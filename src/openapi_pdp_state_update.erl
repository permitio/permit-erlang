-module(openapi_pdp_state_update).

-export([encode/1]).

-export_type([openapi_pdp_state_update/0]).

-type openapi_pdp_state_update() ::
    #{
        'pdp_instance_id' := binary(),
        'state' := openapi_pdp_state:openapi_pdp_state()
    }.

-spec encode(openapi_pdp_state_update()) -> map().
encode(#{'pdp_instance_id' := _, 'state' := _} = Value) ->
    maps:with(['pdp_instance_id', 'state'], Value).
