-module(roles_example).
-moduledoc """
Creates a role that may read documents, lets it read folders too, and changes several roles at once.

The environment needs the resources `document` and `folder` with the action `read`.
""".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    ok = one_role(Permit),
    several_roles(Permit).

one_role(Permit) ->
    {ok, _} = permitio_roles:create(Permit, #{
        key => ~"auditor", name => ~"Auditor", permissions => [~"document:read"]
    }),
    %% Adds to the permissions. An update would replace them.
    {ok, _} = permitio_roles:assign_permissions(Permit, ~"auditor", [~"folder:read"]),
    {ok, #{permissions := Permissions}} = permitio_roles:get(Permit, ~"auditor"),
    io:format("the auditor has ~p~n", [Permissions]),
    {ok, _} = permitio_roles:remove_permissions(Permit, ~"auditor", [~"document:read"]),
    {ok, _} = permitio_roles:update(Permit, ~"auditor", #{description => ~"Reads folders"}),
    ok.

several_roles(Permit) ->
    %% Replaces the auditor, which loses the description, and creates the other role.
    {ok, #{created := Created, updated := Updated}} = permitio_roles:bulk_replace(Permit, [
        #{key => ~"auditor", name => ~"Auditor", permissions => [~"document:read"]},
        #{
            key => ~"lead_auditor",
            name => ~"Lead auditor",
            extended_roles => [~"auditor"],
            attributes => #{team => ~"finance"}
        }
    ]),
    io:format("created ~p, replaced ~p~n", [Created, Updated]),
    {ok, Extended} = permitio_roles:ancestors(Permit, ~"lead_auditor"),
    io:format("the lead auditor extends ~p~n", [[Key || #{key := Key} <- Extended]]),
    {ok, Extending} = permitio_roles:descendants(Permit, ~"auditor"),
    io:format("the auditor is extended by ~p~n", [[Key || #{key := Key} <- Extending]]),

    {ok, #{items := First}} = permitio_roles:list(Permit, #{per_page => 5}),
    io:format("the first page has ~p roles~n", [length(First)]),
    Finance = permitio_roles:all(Permit, #{attributes => #{team => ~"finance"}}),
    {ok, Found} = permitio_pages:to_list(Finance),
    io:format("finance has ~p~n", [[Key || #{key := Key} <- Found]]),

    ok = permitio_roles:delete(Permit, ~"lead_auditor"),
    permitio_roles:delete(Permit, ~"auditor").
