-module(openapi_condition_set_rule_remove).

-export([encode/1]).

-export_type([openapi_condition_set_rule_remove/0]).

-type openapi_condition_set_rule_remove() ::
    #{
        'user_set' := binary(),
        'permission' := binary(),
        'resource_set' := binary(),
        'is_role' => boolean(),
        'is_resource' => boolean()
    }.

-spec encode(openapi_condition_set_rule_remove()) -> map().
encode(#{'user_set' := _, 'permission' := _, 'resource_set' := _} = Value) ->
    maps:with(['user_set', 'permission', 'resource_set', 'is_role', 'is_resource'], Value).
