-module(openapi_webhook_update).

-export([encode/1]).

-export_type([openapi_webhook_update/0]).

-type openapi_webhook_update() ::
    #{
        'url' => binary(),
        'bearer_token' => binary()
    }.

-spec encode(openapi_webhook_update()) -> map().
encode(#{} = Value) ->
    maps:with(['url', 'bearer_token'], Value).
