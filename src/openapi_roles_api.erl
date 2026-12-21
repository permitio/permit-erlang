-module(openapi_roles_api).

-export([
    add_parent_role/5, add_parent_role/6,
    assign_permissions_to_role/5, assign_permissions_to_role/6,
    create_role/4, create_role/5,
    delete_role/4, delete_role/5,
    get_role/4, get_role/5,
    list_roles/3, list_roles/4,
    remove_parent_role/5, remove_parent_role/6,
    remove_permissions_from_role/5, remove_permissions_from_role/6,
    update_role/5, update_role/6
]).

%% @doc Add Parent Role
%% This endpoint is part of the role hierarchy feature.  Makes role with id `role_id` extend the
%% role with id `parent_role_id`. In other words, `role_id` will automatically be assigned any
%% permissions that are granted to `parent_role_id`.  We can say the `role_id` **extends**
%% `parent_role_id` or **inherits** from `parent_role_id`.  If `role_id` is already an ancestor
%% of `parent_role_id`, the request will fail with HTTP 400 to prevent a cycle in the role
%% hierarchy.
-spec add_parent_role(ctx:t(), binary(), binary(), binary(), binary()) ->
    openapi_utils:result().
add_parent_role(Ctx, ProjId, EnvId, RoleId, ParentRoleId) ->
    add_parent_role(Ctx, ProjId, EnvId, RoleId, ParentRoleId, #{}).

-spec add_parent_role(ctx:t(), binary(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
add_parent_role(Ctx, ProjId, EnvId, RoleId, ParentRoleId, Optional) ->
    Path = [
        <<"v2">>, <<"schema">>, ProjId, EnvId, <<"roles">>, RoleId, <<"parents">>, ParentRoleId
    ],
    openapi_utils:request(Ctx, put, Path, #{}, Optional).

%% @doc Assign Permissions To Role
%% Assign permissions to role.  If some of the permissions specified are already unassigned,
%% will skip them.
-spec assign_permissions_to_role(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_add_role_permissions:openapi_add_role_permissions()
) -> openapi_utils:result().
assign_permissions_to_role(Ctx, ProjId, EnvId, RoleId, OpenapiAddRolePermissions) ->
    assign_permissions_to_role(Ctx, ProjId, EnvId, RoleId, OpenapiAddRolePermissions, #{}).

-spec assign_permissions_to_role(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_add_role_permissions:openapi_add_role_permissions(),
    openapi_utils:options()
) -> openapi_utils:result().
assign_permissions_to_role(Ctx, ProjId, EnvId, RoleId, OpenapiAddRolePermissions, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"roles">>, RoleId, <<"permissions">>],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiAddRolePermissions}, Optional).

%% @doc Create Role
%% Creates a new tenant role.
-spec create_role(ctx:t(), binary(), binary(), openapi_role_create:openapi_role_create()) ->
    openapi_utils:result().
create_role(Ctx, ProjId, EnvId, OpenapiRoleCreate) ->
    create_role(Ctx, ProjId, EnvId, OpenapiRoleCreate, #{}).

-spec create_role(
    ctx:t(),
    binary(),
    binary(),
    openapi_role_create:openapi_role_create(),
    openapi_utils:options()
) -> openapi_utils:result().
create_role(Ctx, ProjId, EnvId, OpenapiRoleCreate, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"roles">>],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiRoleCreate}, Optional).

%% @doc Delete Role
%% Deletes a tenant role and all its related data. This includes any permissions granted to said
%% role.
-spec delete_role(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
delete_role(Ctx, ProjId, EnvId, RoleId) ->
    delete_role(Ctx, ProjId, EnvId, RoleId, #{}).

-spec delete_role(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
delete_role(Ctx, ProjId, EnvId, RoleId, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"roles">>, RoleId],
    openapi_utils:request(Ctx, delete, Path, #{}, Optional).

%% @doc Get Role
%% Gets a single tenant role, if such role exists.
-spec get_role(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
get_role(Ctx, ProjId, EnvId, RoleId) ->
    get_role(Ctx, ProjId, EnvId, RoleId, #{}).

-spec get_role(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
get_role(Ctx, ProjId, EnvId, RoleId, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"roles">>, RoleId],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc List Roles
%% Lists all tenant roles.
-spec list_roles(ctx:t(), binary(), binary()) -> openapi_utils:result().
list_roles(Ctx, ProjId, EnvId) ->
    list_roles(Ctx, ProjId, EnvId, #{}).

-spec list_roles(ctx:t(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
list_roles(Ctx, ProjId, EnvId, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"roles">>],
    openapi_utils:request(Ctx, get, Path, #{params => ['page', 'per_page']}, Optional).

%% @doc Remove Parent Role
%% This endpoint is part of the role hierarchy feature.  Removes `parent_role_id` from the list
%% of parent roles of role with id `role_id`. In other words, `role_id` will no longer be
%% automatically assigned permissions that are granted to `parent_role_id`.  We can say the
%% `role_id` **not longer extends** `parent_role_id` or **no longer inherits** from
%% `parent_role_id`.
-spec remove_parent_role(ctx:t(), binary(), binary(), binary(), binary()) ->
    openapi_utils:result().
remove_parent_role(Ctx, ProjId, EnvId, RoleId, ParentRoleId) ->
    remove_parent_role(Ctx, ProjId, EnvId, RoleId, ParentRoleId, #{}).

-spec remove_parent_role(
    ctx:t(), binary(), binary(), binary(), binary(), openapi_utils:options()
) ->
    openapi_utils:result().
remove_parent_role(Ctx, ProjId, EnvId, RoleId, ParentRoleId, Optional) ->
    Path = [
        <<"v2">>, <<"schema">>, ProjId, EnvId, <<"roles">>, RoleId, <<"parents">>, ParentRoleId
    ],
    openapi_utils:request(Ctx, delete, Path, #{}, Optional).

%% @doc Remove Permissions From Role
%% Remove permissions from role.  If some of the permissions specified are already unassigned,
%% will skip them.
-spec remove_permissions_from_role(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_remove_role_permissions:openapi_remove_role_permissions()
) -> openapi_utils:result().
remove_permissions_from_role(Ctx, ProjId, EnvId, RoleId, OpenapiRemoveRolePermissions) ->
    remove_permissions_from_role(Ctx, ProjId, EnvId, RoleId, OpenapiRemoveRolePermissions, #{}).

-spec remove_permissions_from_role(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_remove_role_permissions:openapi_remove_role_permissions(),
    openapi_utils:options()
) -> openapi_utils:result().
remove_permissions_from_role(
    Ctx, ProjId, EnvId, RoleId, OpenapiRemoveRolePermissions, Optional
) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"roles">>, RoleId, <<"permissions">>],
    openapi_utils:request(Ctx, delete, Path, #{body => OpenapiRemoveRolePermissions}, Optional).

%% @doc Update Role
%% Partially updates a tenant role. Fields that will be provided will be completely overwritten.
-spec update_role(
    ctx:t(), binary(), binary(), binary(), openapi_role_update:openapi_role_update()
) ->
    openapi_utils:result().
update_role(Ctx, ProjId, EnvId, RoleId, OpenapiRoleUpdate) ->
    update_role(Ctx, ProjId, EnvId, RoleId, OpenapiRoleUpdate, #{}).

-spec update_role(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_role_update:openapi_role_update(),
    openapi_utils:options()
) -> openapi_utils:result().
update_role(Ctx, ProjId, EnvId, RoleId, OpenapiRoleUpdate, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"roles">>, RoleId],
    openapi_utils:request(Ctx, patch, Path, #{body => OpenapiRoleUpdate}, Optional).
