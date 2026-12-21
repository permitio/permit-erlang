-module(openapi_opal_client).

-export([encode/1]).

-export_type([openapi_opal_client/0]).

-type openapi_opal_client() ::
    #{
        'DATA_TOPICS' := list(),
        'CLIENT_TOKEN' := binary(),
        'SERVER_URL' := binary(),
        'SERVER_WS_URL' := binary(),
        'SERVER_PUBSUB_URL' := binary(),
        'DEFAULT_DATA_SOURCES_CONFIG_URL' := binary(),
        'SCOPE_ID' => binary()
    }.

-spec encode(openapi_opal_client()) -> map().
encode(
    #{
        'DATA_TOPICS' := _,
        'CLIENT_TOKEN' := _,
        'SERVER_URL' := _,
        'SERVER_WS_URL' := _,
        'SERVER_PUBSUB_URL' := _,
        'DEFAULT_DATA_SOURCES_CONFIG_URL' := _
    } = Value
) ->
    maps:with(
        [
            'DATA_TOPICS',
            'CLIENT_TOKEN',
            'SERVER_URL',
            'SERVER_WS_URL',
            'SERVER_PUBSUB_URL',
            'DEFAULT_DATA_SOURCES_CONFIG_URL',
            'SCOPE_ID'
        ],
        Value
    ).
