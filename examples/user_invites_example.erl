-module(user_invites_example).
-moduledoc """
Invites a person to the tenant of a colleague, with the same role, and makes the person a user.

The environment needs the tenant `engineering` and the role `viewer`.
""".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    {ok, _} = permitio_users:create(Permit, #{key => ~"grace"}),
    %% An invite has the IDs of the role and the tenant, and not their keys. An assignment has both.
    {ok, #{role_id := RoleId, tenant_id := TenantId}} =
        permitio_users:assign_role(Permit, ~"grace", #{
            role => ~"viewer", tenant => ~"engineering"
        }),
    {ok, #{id := Id, email := Email}} = permitio_user_invites:create(Permit, #{
        email => ~"heidi@example.com",
        role_id => RoleId,
        tenant_id => TenantId,
        status => ~"pending"
    }),
    %% The email in a reply is a function, so that no print shows it by accident.
    io:format("invited ~ts~n", [Email()]),
    ok = correct_the_name(Permit, Id),
    ok = show_invites(Permit),

    %% Once the person has accepted:
    {ok, #{key := Key}} = permitio_user_invites:approve(Permit, Id, #{
        email => ~"heidi@example.com", key => ~"heidi"
    }),
    io:format("~ts is a user now~n", [Key]),

    ok = permitio_user_invites:delete(Permit, Id),
    permitio_users:bulk_delete(Permit, [~"grace", ~"heidi"]).

%% An update needs every field, so it takes the others from the invite.
correct_the_name(Permit, Id) ->
    {ok, Invite} = permitio_user_invites:get(Permit, Id),
    Fields = maps:with(
        [email, first_name, key, last_name, resource_instance_id, role_id, status, tenant_id],
        Invite
    ),
    {ok, _} = permitio_user_invites:update(Permit, Id, Fields#{first_name := ~"Heidi"}),
    ok.

show_invites(Permit) ->
    {ok, #{total_count := Total}} = permitio_user_invites:list(Permit, #{per_page => 1}),
    io:format("the environment has ~p invites~n", [Total]),
    InTenant = permitio_user_invites:all(Permit, #{tenant => ~"engineering"}),
    {ok, Invites} = permitio_pages:to_list(InTenant),
    [
        io:format("the invite ~ts is ~ts~n", [Id, Status])
     || #{id := Id, status := Status} <- Invites
    ],
    ok.
