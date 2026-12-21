-module(openapi_webhook_create).

-export([encode/1]).

-export_type([openapi_webhook_create/0]).

-type openapi_webhook_create() ::
    #{
        'url' := binary(),
        'bearer_token' => binary()
    }.

-spec encode(openapi_webhook_create()) -> map().
encode(#{'url' := _} = Value) ->
    maps:with(['url', 'bearer_token'], Value).
