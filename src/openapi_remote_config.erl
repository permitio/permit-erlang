-module(openapi_remote_config).

-export([encode/1]).

-export_type([openapi_remote_config/0]).

-type openapi_remote_config() ::
    #{
        'opal_common' => map(),
        'opal_client' := openapi_opal_client:openapi_opal_client(),
        'pdp' => openapi_pdp:openapi_pdp(),
        'context' := openapi_pdp_context:openapi_pdp_context()
    }.

-spec encode(openapi_remote_config()) -> map().
encode(#{'opal_client' := _, 'context' := _} = Value) ->
    maps:with(['opal_common', 'opal_client', 'pdp', 'context'], Value).
