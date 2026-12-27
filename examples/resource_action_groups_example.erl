-module(resource_action_groups_example).
-moduledoc """
Puts several actions of a resource into one group, and changes and deletes the group.

It creates the resource `report` for this, and deletes it at the end.
""".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    {ok, _} = permitio_resources:create(Permit, #{
        key => ~"report",
        name => ~"Report",
        actions => #{read => #{}, write => #{}, share => #{}}
    }),
    {ok, _} = permitio_resource_action_groups:create(Permit, ~"report", #{
        key => ~"editing", name => ~"Editing", actions => [~"read", ~"write"]
    }),

    %% The new list replaces the old one, so it names all actions of the group.
    {ok, _} = permitio_resource_action_groups:update(Permit, ~"report", ~"editing", #{
        actions => [~"read", ~"write", ~"share"]
    }),
    {ok, #{actions := Actions}} =
        permitio_resource_action_groups:get(Permit, ~"report", ~"editing"),
    io:format("editing stands for ~p~n", [Actions]),

    {ok, Groups} = permitio_pages:to_list(permitio_resource_action_groups:all(Permit, ~"report")),
    [io:format("~ts has the key ~ts~n", [Name, Key]) || #{key := Key, name := Name} <- Groups],

    ok = permitio_resource_action_groups:delete(Permit, ~"report", ~"editing"),
    {ok, #{items := Left}} = permitio_resource_action_groups:list(Permit, ~"report"),
    io:format("groups that are left: ~p~n", [length(Left)]),
    permitio_resources:delete(Permit, ~"report").
