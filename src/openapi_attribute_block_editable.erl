-module(openapi_attribute_block_editable).

-export([encode/1]).

-export_type([openapi_attribute_block_editable/0]).

-type openapi_attribute_block_editable() ::
    #{
        'type' := openapi_attribute_type:openapi_attribute_type(),
        'description' => binary()
    }.

-spec encode(openapi_attribute_block_editable()) -> map().
encode(#{'type' := _} = Value) ->
    maps:with(['type', 'description'], Value).
