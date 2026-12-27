-module(environments_example).
-moduledoc """
Creates environments in a project, copies the policy of one into another, and deletes them again.

The API key is one of the organization or of the project `shop`, which has to exist.
""".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    {ok, _} = permitio_environments:create(Permit, ~"shop", #{key => ~"dev", name => ~"Dev"}),
    {ok, _} = permitio_environments:update(Permit, ~"shop", ~"dev", #{description => ~"For tests"}),
    {ok, #{name := Name}} = permitio_environments:get(Permit, ~"shop", ~"dev"),
    io:format("the environment dev has the name ~ts~n", [Name]),
    {ok, #{stats := #{users := Users}}} = permitio_environments:stats(Permit, ~"shop", ~"dev"),
    io:format("dev has ~p users~n", [Users]),

    copies(Permit),

    {ok, #{items := FirstPage}} = permitio_environments:list(Permit, ~"shop", #{per_page => 5}),
    io:format("the first page has ~p environments~n", [length(FirstPage)]),
    {ok, Environments} = permitio_pages:to_list(permitio_environments:all(Permit, ~"shop")),
    [io:format("found the environment ~ts~n", [Key]) || #{key := Key} <- Environments],
    ok = permitio_environments:delete(Permit, ~"shop", ~"dev-copy"),
    permitio_environments:delete(Permit, ~"shop", ~"dev").

copies(Permit) ->
    %% Into a new environment. It waits for the end of the copy.
    New = #{key => ~"dev-copy", name => ~"Copy of dev"},
    {ok, _} = permitio_environments:copy(Permit, ~"shop", ~"dev", #{
        target_environment => #{new_environment => New}
    }),
    %% Into an environment that exists. `overwrite` replaces what the target has, for good.
    {ok, #{task_id := TaskId}} = permitio_environments:start_copy(Permit, ~"shop", ~"dev", #{
        target_environment => #{existing => ~"dev-copy"}, conflict_strategy => ~"overwrite"
    }),
    %% The API answers when the copy ends, or after 20 seconds.
    {ok, #{status := Status}} = permitio_environments:get_copy_result(
        Permit, ~"shop", ~"dev", TaskId, #{wait => 20_000}
    ),
    io:format("the copy has the status ~ts~n", [Status]).
