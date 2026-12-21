-module(openapi_user_data).

-export([encode/1]).

-export_type([openapi_user_data/0]).

-type openapi_user_data() ::
    #{
        'roleAssignments' => map(),
        'attributes' => map()
    }.

-spec encode(openapi_user_data()) -> map().
encode(#{} = Value) ->
    maps:with(['roleAssignments', 'attributes'], Value).
