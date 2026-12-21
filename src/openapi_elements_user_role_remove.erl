-module(openapi_elements_user_role_remove).

-export([encode/1]).

-export_type([openapi_elements_user_role_remove/0]).

-type openapi_elements_user_role_remove() ::
    #{'role' := binary()}.

-spec encode(openapi_elements_user_role_remove()) -> map().
encode(#{'role' := _} = Value) ->
    maps:with(['role'], Value).
