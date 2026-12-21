-module(openapi_elements_user_role_create).

-export([encode/1]).

-export_type([openapi_elements_user_role_create/0]).

-type openapi_elements_user_role_create() ::
    #{'role' := binary()}.

-spec encode(openapi_elements_user_role_create()) -> map().
encode(#{'role' := _} = Value) ->
    maps:with(['role'], Value).
