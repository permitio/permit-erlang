-module(openapi_role_assignments_api).

-export([
    assign_role/4, assign_role/5,
    list_role_assignments/3, list_role_assignments/4,
    unassign_role/4, unassign_role/5
]).

%% @doc Assign Role
%% Assigns a role to a user within a tenant.  The tenant defines the scope of the assignment. In
%% other words, the role is effective only within the tenant.
-spec assign_role(
    ctx:t(), binary(), binary(), openapi_role_assignment_create:openapi_role_assignment_create()
) -> openapi_utils:result().
assign_role(Ctx, ProjId, EnvId, OpenapiRoleAssignmentCreate) ->
    assign_role(Ctx, ProjId, EnvId, OpenapiRoleAssignmentCreate, #{}).

-spec assign_role(
    ctx:t(),
    binary(),
    binary(),
    openapi_role_assignment_create:openapi_role_assignment_create(),
    openapi_utils:options()
) -> openapi_utils:result().
assign_role(Ctx, ProjId, EnvId, OpenapiRoleAssignmentCreate, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"role_assignments">>],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiRoleAssignmentCreate}, Optional).

%% @doc List Role Assignments
%% Lists the role assignments defined within an environment.  - If the `user` filter is present,
%% will only return the role assignments of that user. - If the `tenant` filter is present, will
%% only return the role assignments in that tenant. - If the `role` filter is present, will only
%% return role assignments that are granting that role.
-spec list_role_assignments(ctx:t(), binary(), binary()) -> openapi_utils:result().
list_role_assignments(Ctx, ProjId, EnvId) ->
    list_role_assignments(Ctx, ProjId, EnvId, #{}).

-spec list_role_assignments(ctx:t(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
list_role_assignments(Ctx, ProjId, EnvId, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"role_assignments">>],
    openapi_utils:request(
        Ctx, get, Path, #{params => ['user', 'role', 'tenant', 'page', 'per_page']}, Optional
    ).

%% @doc Unassign Role
%% Unassigns a user role within a tenant.  The tenant defines the scope of the assignment. In
%% other words, the role is effective only within the tenant.  If the role is not actually
%% assigned, will return 404.
-spec unassign_role(
    ctx:t(), binary(), binary(), openapi_role_assignment_remove:openapi_role_assignment_remove()
) -> openapi_utils:result().
unassign_role(Ctx, ProjId, EnvId, OpenapiRoleAssignmentRemove) ->
    unassign_role(Ctx, ProjId, EnvId, OpenapiRoleAssignmentRemove, #{}).

-spec unassign_role(
    ctx:t(),
    binary(),
    binary(),
    openapi_role_assignment_remove:openapi_role_assignment_remove(),
    openapi_utils:options()
) -> openapi_utils:result().
unassign_role(Ctx, ProjId, EnvId, OpenapiRoleAssignmentRemove, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"role_assignments">>],
    openapi_utils:request(Ctx, delete, Path, #{body => OpenapiRoleAssignmentRemove}, Optional).
