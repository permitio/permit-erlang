-module(elements_configs_example).
-moduledoc """
Creates the configuration of an Element that manages users, changes it and deletes it.

The environment needs the role `admin`. The configurations of Elements are early access: the API can
change, and these functions with it, also in a minor release.
""".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    {ok, _} = permitio_elements_configs:create(Permit, #{
        key => ~"members",
        name => ~"Members",
        elements_type => ~"user_management",
        settings => #{},
        roles_to_levels => #{'LEVEL_1' => [~"admin"]}
    }),
    %% The reply to `create` does not have the roles yet, and this one does.
    {ok, #{roles_to_levels := Levels}} = permitio_elements_configs:get(Permit, ~"members"),
    [
        io:format("~ts: ~p~n", [Level, [Key || #{key := Key} <- Roles]])
     || Level := Roles <- Levels
    ],

    %% A role that is left out keeps its level.
    {ok, _} = permitio_elements_configs:update(Permit, ~"members", #{
        name => ~"All members", roles_to_levels => #{}
    }),
    {ok, #{items := Page}} = permitio_elements_configs:list(Permit, #{per_page => 5}),
    io:format("the first page has ~b configurations~n", [length(Page)]),
    {ok, Names} = permitio_pages:fold(
        fun(#{name := Name}, Names) -> [Name | Names] end,
        [],
        permitio_elements_configs:all(Permit)
    ),
    io:format("the configurations are ~p~n", [Names]),
    permitio_elements_configs:delete(Permit, ~"members").
