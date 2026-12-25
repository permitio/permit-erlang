-module(users_example).
-moduledoc """
Saves a user at the login, gives the user a role in a tenant, and changes several users at once.

The environment needs the tenant `engineering` and the role `viewer`.
""".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    ok = one_user(Permit),
    several_users(Permit).

one_user(Permit) ->
    %% Creates the user, or updates the one with this key.
    {ok, #{created := IsNew}} = permitio_users:sync(Permit, #{
        key => ~"carol", email => ~"carol@example.com"
    }),
    io:format("carol is new: ~p~n", [IsNew]),
    {ok, _} = permitio_users:update(Permit, ~"carol", #{attributes => #{level => 3}}),
    {ok, #{email := Email}} = permitio_users:get(Permit, ~"carol"),
    %% The email in a reply is a function, so that no print shows it by accident.
    io:format("the address of carol is ~ts~n", [Email()]),

    Role = #{role => ~"viewer", tenant => ~"engineering"},
    {ok, _} = permitio_users:assign_role(Permit, ~"carol", Role),
    {ok, Assignments} =
        permitio_pages:to_list(permitio_users:get_assigned_roles(Permit, ~"carol")),
    [io:format("carol is ~ts in ~ts~n", [R, T]) || #{role := R, tenant := T} <- Assignments],
    ok = permitio_users:unassign_role(Permit, ~"carol", Role),
    permitio_users:delete(Permit, ~"carol").

several_users(Permit) ->
    {ok, _} = permitio_users:create(Permit, #{key => ~"dave", first_name => ~"Dave"}),
    ok = permitio_users:bulk_create(Permit, [#{key => ~"erin"}, #{key => ~"frank"}]),
    ok = permitio_users:bulk_replace(Permit, [#{key => ~"erin", first_name => ~"Erin"}]),
    {ok, #{total_count := Total}} = permitio_users:list(Permit, #{per_page => 1}),
    io:format("the environment has ~p users~n", [Total]),
    {ok, Found} = permitio_pages:fold(
        fun(#{key := Key}, Keys) -> [Key | Keys] end,
        [],
        permitio_users:all(Permit, #{search => ~"erin"})
    ),
    io:format("found ~p~n", [Found]),
    permitio_users:bulk_delete(Permit, [~"dave", ~"erin", ~"frank"]).
