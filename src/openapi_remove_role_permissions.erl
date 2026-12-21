-module(openapi_remove_role_permissions).

-export([encode/1]).

-export_type([openapi_remove_role_permissions/0]).

-type openapi_remove_role_permissions() ::
    #{'permissions' := list()}.

-spec encode(openapi_remove_role_permissions()) -> map().
encode(#{'permissions' := _} = Value) ->
    maps:with(['permissions'], Value).
