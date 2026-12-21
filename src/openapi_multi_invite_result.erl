-module(openapi_multi_invite_result).

-export([encode/1]).

-export_type([openapi_multi_invite_result/0]).

-type openapi_multi_invite_result() ::
    #{
        'success' := list(),
        'failed' => list()
    }.

-spec encode(openapi_multi_invite_result()) -> map().
encode(#{'success' := _} = Value) ->
    maps:with(['success', 'failed'], Value).
