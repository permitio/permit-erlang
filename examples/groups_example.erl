-module(groups_example).
-moduledoc """
Creates a group whose members can review one document, and lets another group join it.

The environment needs the tenant `engineering`, the role `reviewer` of the resource `document`, and
the document `report-7` in that tenant.
""".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    [
        {ok, _} = permitio_groups:create(Permit, #{
            group_instance_key => Key, group_tenant => ~"engineering"
        })
     || Key <- [~"support", ~"trainees"]
    ],
    ok = roles_and_users(Permit),
    ok = a_group_in_a_group(Permit),
    ok = permitio_groups:delete(Permit, ~"trainees"),
    permitio_groups:delete(Permit, ~"support").

roles_and_users(Permit) ->
    Role = #{
        role => ~"reviewer",
        resource => ~"document",
        resource_instance => ~"report-7",
        tenant => ~"engineering"
    },
    {ok, _} = permitio_groups:assign_role_to_group(Permit, ~"support", Role),
    {ok, _} = permitio_users:create(Permit, #{key => ~"grace"}),
    Tenant = #{tenant => ~"engineering"},
    {ok, _} = permitio_groups:assign_user_to_group(Permit, ~"grace", ~"support", Tenant),
    io:put_chars("grace can review report-7 as a member of support\n"),

    %% The lists of one group are early access: they can change in a minor release.
    {ok, #{items := Roles}} = permitio_groups:list_roles(Permit, ~"support"),
    [io:format("support has the role ~ts~n", [Key]) || #{key := Key} <- Roles],
    permitio_users:delete(Permit, ~"grace").

a_group_in_a_group(Permit) ->
    %% The members of trainees get the roles of support, and not the reverse.
    Support = #{group_instance_key => ~"support"},
    {ok, _} = permitio_groups:join_group(Permit, ~"trainees", Support),
    {ok, Parents} = permitio_pages:to_list(permitio_groups:all_parents(Permit, ~"support")),
    [io:format("~ts joined support~n", [Key]) || #{group_instance_key := Key} <- Parents],
    permitio_groups:leave_group(Permit, ~"trainees", Support).
