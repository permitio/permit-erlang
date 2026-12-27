-module(user_attributes_example).
-moduledoc "Defines an attribute of users, saves a user with a value for it, and removes both.".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    {ok, #{type := Type}} = permitio_user_attributes:create(Permit, #{
        key => ~"office", type => ~"string", description => ~"Where the user works"
    }),
    io:format("office is a ~ts~n", [Type]),
    {ok, _} = permitio_users:sync(Permit, #{
        key => ~"grace", attributes => #{office => ~"Berlin"}
    }),

    {ok, _} = permitio_user_attributes:update(Permit, ~"office", #{
        description => ~"The city where the user works"
    }),
    {ok, #{description := Description}} = permitio_user_attributes:get(Permit, ~"office"),
    io:format("office: ~ts~n", [Description]),
    {ok, #{items := Items}} = permitio_user_attributes:list(Permit, #{per_page => 10}),
    io:format("the first page has ~p attributes~n", [length(Items)]),
    {ok, Attributes} = permitio_pages:to_list(permitio_user_attributes:all(Permit)),
    [io:format("~ts is a ~ts~n", [K, T]) || #{key := K, type := T} <- Attributes],

    ok = permitio_users:delete(Permit, ~"grace"),
    permitio_user_attributes:delete(Permit, ~"office").
