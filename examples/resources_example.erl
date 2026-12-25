-module(resources_example).
-moduledoc """
Defines a resource with its actions, an attribute and a role, changes it, and deletes it.
""".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    {ok, _} = permitio_resources:create(Permit, #{
        key => ~"invoice",
        name => ~"Invoice",
        type_attributes => #{owner => ~"billing"},
        actions => #{read => #{}, pay => #{name => ~"Pay"}},
        attributes => #{amount => #{type => ~"number"}},
        roles => #{clerk => #{name => ~"Clerk", permissions => [~"read"]}}
    }),
    {ok, _} = permitio_resources:update(Permit, ~"invoice", #{description => ~"A bill to pay"}),
    {ok, #{actions := Actions}} = permitio_resources:get(Permit, ~"invoice"),
    io:format("an invoice has the actions ~p~n", [maps:keys(Actions)]),

    %% The new definition names all actions to keep, so `pay` is deleted here.
    {ok, #{roles := Roles}} = permitio_resources:replace(Permit, ~"invoice", #{
        name => ~"Invoice", actions => #{read => #{}, approve => #{name => ~"Approve"}}
    }),
    io:format("the roles stay: ~p~n", [maps:keys(Roles)]),

    {ok, #{total_count := Total}} = permitio_resources:list(Permit, #{
        include_total_count => true, per_page => 1
    }),
    io:format("the environment has ~p resources~n", [Total]),
    {ok, Found} = permitio_pages:to_list(
        permitio_resources:all(Permit, #{attributes => #{owner => ~"billing"}})
    ),
    [io:format("billing owns ~ts~n", [Name]) || #{name := Name} <- Found],
    permitio_resources:delete(Permit, ~"invoice").
