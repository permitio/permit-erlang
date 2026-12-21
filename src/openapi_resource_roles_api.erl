-module(openapi_resource_roles_api).

-export([
    add_parent_resource_role/6, add_parent_resource_role/7,
    assign_permissions_to_resource_role/6, assign_permissions_to_resource_role/7,
    create_resource_role/5, create_resource_role/6,
    delete_resource_role/5, delete_resource_role/6,
    get_resource_role/5, get_resource_role/6,
    list_resource_roles/4, list_resource_roles/5,
    remove_parent_resource_role/6, remove_parent_resource_role/7,
    remove_permissions_from_resource_role/6, remove_permissions_from_resource_role/7,
    update_resource_role/6, update_resource_role/7
]).

%% @doc Add Parent Role
%% This endpoint is part of the role hierarchy feature.  Makes role with id `role_id` extend the
%% role with id `parent_role_id`. In other words, `role_id` will automatically be assigned any
%% permissions that are granted to `parent_role_id`.  We can say the `role_id` **extends**
%% `parent_role_id` or **inherits** from `parent_role_id`.  If `role_id` is already an ancestor
%% of `parent_role_id`, the request will fail with HTTP 400 to prevent a cycle in the role
%% hierarchy.  Both roles must be defined on the same resource, identified by id `resource_id`.
-spec add_parent_resource_role(ctx:t(), binary(), binary(), binary(), binary(), binary()) ->
    openapi_utils:result().
add_parent_resource_role(Ctx, ProjId, EnvId, ResourceId, RoleId, ParentRoleId) ->
    add_parent_resource_role(Ctx, ProjId, EnvId, ResourceId, RoleId, ParentRoleId, #{}).

-spec add_parent_resource_role(
    ctx:t(), binary(), binary(), binary(), binary(), binary(), openapi_utils:options()
) -> openapi_utils:result().
add_parent_resource_role(Ctx, ProjId, EnvId, ResourceId, RoleId, ParentRoleId, Optional) ->
    Path = [
        <<"v2">>,
        <<"schema">>,
        ProjId,
        EnvId,
        <<"resources">>,
        ResourceId,
        <<"roles">>,
        RoleId,
        <<"parents">>,
        ParentRoleId
    ],
    openapi_utils:request(Ctx, put, Path, #{}, Optional).

%% @doc Assign Permissions to Role
%% Assign permissions to role.  If some of the permissions specified are already unassigned,
%% will skip them.
-spec assign_permissions_to_resource_role(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    binary(),
    openapi_add_role_permissions:openapi_add_role_permissions()
) -> openapi_utils:result().
assign_permissions_to_resource_role(
    Ctx, ProjId, EnvId, ResourceId, RoleId, OpenapiAddRolePermissions
) ->
    assign_permissions_to_resource_role(
        Ctx, ProjId, EnvId, ResourceId, RoleId, OpenapiAddRolePermissions, #{}
    ).

-spec assign_permissions_to_resource_role(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    binary(),
    openapi_add_role_permissions:openapi_add_role_permissions(),
    openapi_utils:options()
) -> openapi_utils:result().
assign_permissions_to_resource_role(
    Ctx, ProjId, EnvId, ResourceId, RoleId, OpenapiAddRolePermissions, Optional
) ->
    Path = [
        <<"v2">>,
        <<"schema">>,
        ProjId,
        EnvId,
        <<"resources">>,
        ResourceId,
        <<"roles">>,
        RoleId,
        <<"permissions">>
    ],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiAddRolePermissions}, Optional).

%% @doc Create Resource Role
%% Creates a new role associated with the resource.
-spec create_resource_role(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_resource_role_create:openapi_resource_role_create()
) -> openapi_utils:result().
create_resource_role(Ctx, ProjId, EnvId, ResourceId, OpenapiResourceRoleCreate) ->
    create_resource_role(Ctx, ProjId, EnvId, ResourceId, OpenapiResourceRoleCreate, #{}).

-spec create_resource_role(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_resource_role_create:openapi_resource_role_create(),
    openapi_utils:options()
) -> openapi_utils:result().
create_resource_role(Ctx, ProjId, EnvId, ResourceId, OpenapiResourceRoleCreate, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"resources">>, ResourceId, <<"roles">>],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiResourceRoleCreate}, Optional).

%% @doc Delete Resource Role
%% Deletes the role and all its related data. This includes any permissions granted to said
%% role.
-spec delete_resource_role(ctx:t(), binary(), binary(), binary(), binary()) ->
    openapi_utils:result().
delete_resource_role(Ctx, ProjId, EnvId, ResourceId, RoleId) ->
    delete_resource_role(Ctx, ProjId, EnvId, ResourceId, RoleId, #{}).

-spec delete_resource_role(
    ctx:t(), binary(), binary(), binary(), binary(), openapi_utils:options()
) -> openapi_utils:result().
delete_resource_role(Ctx, ProjId, EnvId, ResourceId, RoleId, Optional) ->
    Path = [
        <<"v2">>, <<"schema">>, ProjId, EnvId, <<"resources">>, ResourceId, <<"roles">>, RoleId
    ],
    openapi_utils:request(Ctx, delete, Path, #{}, Optional).

%% @doc Get Resource Role
%% Gets a single role defined on the resource, if such role exists.
-spec get_resource_role(ctx:t(), binary(), binary(), binary(), binary()) ->
    openapi_utils:result().
get_resource_role(Ctx, ProjId, EnvId, ResourceId, RoleId) ->
    get_resource_role(Ctx, ProjId, EnvId, ResourceId, RoleId, #{}).

-spec get_resource_role(
    ctx:t(), binary(), binary(), binary(), binary(), openapi_utils:options()
) ->
    openapi_utils:result().
get_resource_role(Ctx, ProjId, EnvId, ResourceId, RoleId, Optional) ->
    Path = [
        <<"v2">>, <<"schema">>, ProjId, EnvId, <<"resources">>, ResourceId, <<"roles">>, RoleId
    ],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc List Resource Roles
%% Lists all the roles defined on the resource.
-spec list_resource_roles(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
list_resource_roles(Ctx, ProjId, EnvId, ResourceId) ->
    list_resource_roles(Ctx, ProjId, EnvId, ResourceId, #{}).

-spec list_resource_roles(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
list_resource_roles(Ctx, ProjId, EnvId, ResourceId, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"resources">>, ResourceId, <<"roles">>],
    openapi_utils:request(Ctx, get, Path, #{params => ['page', 'per_page']}, Optional).

%% @doc Remove Parent Role
%% This endpoint is part of the role hierarchy feature.  Removes `parent_role_id` from the list
%% of parent roles of role with id `role_id`. In other words, `role_id` will no longer be
%% automatically assigned permissions that are granted to `parent_role_id`.  We can say the
%% `role_id` **not longer extends** `parent_role_id` or **no longer inherits** from
%% `parent_role_id`.  Both roles must be defined on the same resource, identified by id
%% `resource_id`.
-spec remove_parent_resource_role(ctx:t(), binary(), binary(), binary(), binary(), binary()) ->
    openapi_utils:result().
remove_parent_resource_role(Ctx, ProjId, EnvId, ResourceId, RoleId, ParentRoleId) ->
    remove_parent_resource_role(Ctx, ProjId, EnvId, ResourceId, RoleId, ParentRoleId, #{}).

-spec remove_parent_resource_role(
    ctx:t(), binary(), binary(), binary(), binary(), binary(), openapi_utils:options()
) -> openapi_utils:result().
remove_parent_resource_role(Ctx, ProjId, EnvId, ResourceId, RoleId, ParentRoleId, Optional) ->
    Path = [
        <<"v2">>,
        <<"schema">>,
        ProjId,
        EnvId,
        <<"resources">>,
        ResourceId,
        <<"roles">>,
        RoleId,
        <<"parents">>,
        ParentRoleId
    ],
    openapi_utils:request(Ctx, delete, Path, #{}, Optional).

%% @doc Remove Permissions from Role
%% Remove permissions from role.  If some of the permissions specified are already unassigned,
%% will skip them.
-spec remove_permissions_from_resource_role(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    binary(),
    openapi_remove_role_permissions:openapi_remove_role_permissions()
) -> openapi_utils:result().
remove_permissions_from_resource_role(
    Ctx, ProjId, EnvId, ResourceId, RoleId, OpenapiRemoveRolePermissions
) ->
    remove_permissions_from_resource_role(
        Ctx, ProjId, EnvId, ResourceId, RoleId, OpenapiRemoveRolePermissions, #{}
    ).

-spec remove_permissions_from_resource_role(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    binary(),
    openapi_remove_role_permissions:openapi_remove_role_permissions(),
    openapi_utils:options()
) -> openapi_utils:result().
remove_permissions_from_resource_role(
    Ctx, ProjId, EnvId, ResourceId, RoleId, OpenapiRemoveRolePermissions, Optional
) ->
    Path = [
        <<"v2">>,
        <<"schema">>,
        ProjId,
        EnvId,
        <<"resources">>,
        ResourceId,
        <<"roles">>,
        RoleId,
        <<"permissions">>
    ],
    openapi_utils:request(Ctx, delete, Path, #{body => OpenapiRemoveRolePermissions}, Optional).

%% @doc Update Resource Role
%% Partially updates the role defined on a resource. Fields that will be provided will be
%% completely overwritten.
-spec update_resource_role(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    binary(),
    openapi_resource_role_update:openapi_resource_role_update()
) -> openapi_utils:result().
update_resource_role(Ctx, ProjId, EnvId, ResourceId, RoleId, OpenapiResourceRoleUpdate) ->
    update_resource_role(
        Ctx, ProjId, EnvId, ResourceId, RoleId, OpenapiResourceRoleUpdate, #{}
    ).

-spec update_resource_role(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    binary(),
    openapi_resource_role_update:openapi_resource_role_update(),
    openapi_utils:options()
) -> openapi_utils:result().
update_resource_role(
    Ctx, ProjId, EnvId, ResourceId, RoleId, OpenapiResourceRoleUpdate, Optional
) ->
    Path = [
        <<"v2">>, <<"schema">>, ProjId, EnvId, <<"resources">>, ResourceId, <<"roles">>, RoleId
    ],
    openapi_utils:request(Ctx, patch, Path, #{body => OpenapiResourceRoleUpdate}, Optional).
