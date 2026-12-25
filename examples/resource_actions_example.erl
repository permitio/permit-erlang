-module(resource_actions_example).
-moduledoc """
Adds an action to a resource, finds the actions with an attribute, and changes and deletes one.

It creates the resource `contract` for this, and deletes it at the end.
""".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    {ok, _} = permitio_resources:create(Permit, #{
        key => ~"contract", name => ~"Contract", actions => #{read => #{}}
    }),
    {ok, #{permission_name := Permission}} =
        permitio_resource_actions:create(Permit, ~"contract", #{
            key => ~"sign", name => ~"Sign", attributes => #{risk => ~"high"}
        }),
    io:format("a role can now have the permission ~ts~n", [Permission]),

    Risky = permitio_resource_actions:all(Permit, ~"contract", #{attributes => #{risk => ~"high"}}),
    {ok, Actions} = permitio_pages:to_list(Risky),
    [io:format("~ts has a high risk~n", [Name]) || #{name := Name} <- Actions],

    {ok, _} = permitio_resource_actions:update(Permit, ~"contract", ~"sign", #{
        description => ~"Sign for the company"
    }),
    {ok, #{description := Description}} =
        permitio_resource_actions:get(Permit, ~"contract", ~"sign"),
    io:format("sign: ~ts~n", [Description]),

    ok = permitio_resource_actions:delete(Permit, ~"contract", ~"sign"),
    {ok, #{items := Left}} = permitio_resource_actions:list(Permit, ~"contract"),
    io:format("actions that are left: ~p~n", [length(Left)]),
    permitio_resources:delete(Permit, ~"contract").
