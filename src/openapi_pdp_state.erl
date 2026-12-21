-module(openapi_pdp_state).

-export([encode/1]).

-export_type([openapi_pdp_state/0]).

-type openapi_pdp_state() ::
    #{'api_version' := integer()}.

-spec encode(openapi_pdp_state()) -> map().
encode(#{'api_version' := _} = Value) ->
    maps:with(['api_version'], Value).
