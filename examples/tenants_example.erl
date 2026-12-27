-module(tenants_example).
-moduledoc """
Creates a tenant for a new customer, adds its first user, and changes several tenants at once.
""".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    case permitio_tenants:create(Permit, #{key => ~"globex", name => ~"Globex"}) of
        {ok, _} ->
            ok = new_customer(Permit),
            several_tenants(Permit);
        {error, #{kind := conflict}} ->
            io:format("there is already a tenant globex, so nothing is changed~n")
    end.

new_customer(Permit) ->
    {ok, _} = permitio_tenants:update(Permit, ~"globex", #{attributes => #{tier => ~"gold"}}),
    {ok, #{attributes := Attributes}} = permitio_tenants:get(Permit, ~"globex"),
    %% The attributes in a reply are a function, so that no print shows them by accident.
    io:format("the attributes of globex are ~p~n", [Attributes()]),

    {ok, _} = permitio_tenants:add_user(Permit, ~"globex", #{
        key => ~"hank", email => ~"hank@example.com"
    }),
    {ok, #{items := Users}} = permitio_tenants:list_tenant_users(Permit, ~"globex"),
    [io:format("~ts belongs to globex~n", [Key]) || #{key := Key} <- Users],
    %% The user has no other tenant, so this deletes the user too.
    ok = permitio_tenants:remove_user(Permit, ~"globex", ~"hank"),
    {ok, Left} = permitio_pages:to_list(permitio_tenants:all_tenant_users(Permit, ~"globex")),
    io:format("globex has ~p users~n", [length(Left)]),
    permitio_tenants:delete(Permit, ~"globex").

several_tenants(Permit) ->
    ok = permitio_tenants:bulk_create(Permit, [
        #{key => ~"initech", name => ~"Initech", attributes => #{tier => ~"free"}},
        #{key => ~"umbrella", name => ~"Umbrella", attributes => #{tier => ~"free"}}
    ]),
    Free = #{attributes => #{tier => ~"free"}},
    {ok, #{total_count := Total}} = permitio_tenants:list(Permit, Free#{
        include_total_count => true, per_page => 1
    }),
    io:format("~p tenants are free~n", [Total]),
    {ok, Names} = permitio_pages:fold(
        fun(#{name := Name}, Names) -> [Name | Names] end, [], permitio_tenants:all(Permit, Free)
    ),
    io:format("their names are ~p~n", [Names]),
    permitio_tenants:bulk_delete(Permit, [~"initech", ~"umbrella"]).
