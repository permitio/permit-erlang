-module(api_keys_example).
-moduledoc """
Reads the API key of an environment, and creates, rotates and deletes a key of its own.

The API key of the client is one of the organization with admin access. The project `shop` has to
exist, with the environment `staging`.
""".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    {ok, #{secret := Secret} = Key} =
        permitio_api_keys:get_environment_key(Permit, ~"shop", ~"staging"),
    %% The secret in a reply is a function, so that no print shows it by accident. A PDP or a client
    %% for this environment needs what it returns.
    io:format("the key of staging: ~p, with ~p characters~n", [Secret, byte_size(Secret())]),

    #{organization_id := Organization, project_id := Project, environment_id := Environment} = Key,
    {ok, #{id := Id}} = permitio_api_keys:create(Permit, #{
        organization_id => Organization,
        project_id => Project,
        environment_id => Environment,
        object_type => ~"env",
        access_level => ~"read",
        name => ~"Reports"
    }),
    {ok, #{name := Name}} = permitio_api_keys:get(Permit, Id),
    io:format("created the key ~ts~n", [Name]),
    %% Whoever uses the key needs the new secret now.
    {ok, #{secret := _}} = permitio_api_keys:rotate_secret(Permit, Id),

    {ok, #{total_count := Total}} = permitio_api_keys:list(Permit, #{per_page => 1}),
    io:format("the organization has ~p keys~n", [Total]),
    {ok, Keys} = permitio_pages:to_list(permitio_api_keys:all(Permit, #{proj_id => Project})),
    io:format("~p of them are for the project shop~n", [length(Keys)]),
    permitio_api_keys:delete(Permit, Id).
