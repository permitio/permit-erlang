-module(openapi_action_block_editable).

-export([encode/1]).

-export_type([openapi_action_block_editable/0]).

-type openapi_action_block_editable() ::
    #{
        'name' => binary(),
        'description' => binary()
    }.

-spec encode(openapi_action_block_editable()) -> map().
encode(#{} = Value) ->
    maps:with(['name', 'description'], Value).
