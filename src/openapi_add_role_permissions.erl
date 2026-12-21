-module(openapi_add_role_permissions).

-export([encode/1]).

-export_type([openapi_add_role_permissions/0]).

-type openapi_add_role_permissions() ::
    #{'permissions' := list()}.

-spec encode(openapi_add_role_permissions()) -> map().
encode(#{'permissions' := _} = Value) ->
    maps:with(['permissions'], Value).
