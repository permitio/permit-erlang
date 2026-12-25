-module(role_assignments_example).
-moduledoc """
Gives a user one role in a tenant and another on one document, lists them, and takes them away.

The environment needs the tenant `engineering` with the document `report-7`, the role `viewer`, and
the role `reviewer` of the resource `document`.
""".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    {ok, _} = permitio_users:sync(Permit, #{key => ~"grace"}),
    InTenant = #{user => ~"grace", role => ~"viewer", tenant => ~"engineering"},
    OnReport = InTenant#{role := ~"reviewer", resource_instance => ~"document:report-7"},
    ok = one_role(Permit, InTenant),
    ok = several_roles(Permit, [InTenant, OnReport]),
    permitio_users:delete(Permit, ~"grace").

one_role(Permit, InTenant) ->
    {ok, #{role := Role, tenant := Tenant}} = permitio_role_assignments:assign(Permit, InTenant),
    io:format("grace is ~ts in ~ts~n", [Role, Tenant]),
    permitio_role_assignments:unassign(Permit, InTenant).

several_roles(Permit, Assignments) ->
    {ok, #{assignments_created := New}} =
        permitio_role_assignments:bulk_assign(Permit, Assignments),
    io:format("~b of ~b assignments are new~n", [New, length(Assignments)]),

    {ok, Held} = permitio_pages:to_list(
        permitio_role_assignments:all(Permit, #{user => ~"grace"})
    ),
    %% The instance is null for a role in the whole tenant.
    [io:format("grace is ~ts of ~ts~n", [R, I]) || #{role := R, resource_instance := I} <- Held],

    {ok, #{total_count := Total, items := Reviewers}} =
        permitio_role_assignments:list_detailed(Permit, #{role => ~"reviewer", per_page => 5}),
    io:format("there are ~p reviewers, such as~n", [Total]),
    [
        io:format("~ts in ~ts~n", [K, N])
     || #{user := #{key := K}, tenant := #{name := N}} <- Reviewers
    ],

    {ok, #{assignments_removed := Removed}} =
        permitio_role_assignments:bulk_unassign(Permit, Assignments),
    io:format("removed ~b assignments~n", [Removed]).
