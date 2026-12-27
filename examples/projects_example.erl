-module(projects_example).
-moduledoc """
Creates a project with one environment, changes its name, and deletes it again.

The API key is one of the organization.
""".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    {ok, _} = permitio_projects:create(Permit, #{
        key => ~"billing",
        name => ~"Billing",
        initial_environments => [#{key => ~"staging", name => ~"Staging"}]
    }),
    %% What the map leaves out stays as it is, and `null` clears a field.
    {ok, _} = permitio_projects:update(Permit, ~"billing", #{
        name => ~"Invoices", description => null
    }),
    {ok, #{name := Name}} = permitio_projects:get(Permit, ~"billing"),
    io:format("the project billing has the name ~ts~n", [Name]),

    {ok, #{items := FirstPage}} = permitio_projects:list(Permit, #{per_page => 5}),
    io:format("the first page has ~p projects~n", [length(FirstPage)]),
    {ok, Projects} = permitio_pages:to_list(permitio_projects:all(Permit)),
    [io:format("found the project ~ts~n", [Key]) || #{key := Key} <- Projects],
    permitio_projects:delete(Permit, ~"billing").
