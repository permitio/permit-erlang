-module(openapi_users_elements_data_api).

-export([
    elements_assign_role_to_user/6, elements_assign_role_to_user/7,
    elements_create_user/5, elements_create_user/6,
    elements_delete_user/5, elements_delete_user/6,
    elements_list_roles/4, elements_list_roles/5,
    elements_list_users/4, elements_list_users/5,
    elements_unassign_role_from_user/6, elements_unassign_role_from_user/7,
    set_config_active/4, set_config_active/5
]).

%% @doc Assign role to user
%% Assigns a role to the user within the tenant.  The tenant defines the scope of the
%% assignment. In other words, the role is effective only within the tenant.
-spec elements_assign_role_to_user(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    binary(),
    openapi_elements_user_role_create:openapi_elements_user_role_create()
) -> openapi_utils:result().
elements_assign_role_to_user(
    Ctx, ProjId, EnvId, ElementsConfigId, UserId, OpenapiElementsUserRoleCreate
) ->
    elements_assign_role_to_user(
        Ctx, ProjId, EnvId, ElementsConfigId, UserId, OpenapiElementsUserRoleCreate, #{}
    ).

-spec elements_assign_role_to_user(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    binary(),
    openapi_elements_user_role_create:openapi_elements_user_role_create(),
    openapi_utils:options()
) -> openapi_utils:result().
elements_assign_role_to_user(
    Ctx, ProjId, EnvId, ElementsConfigId, UserId, OpenapiElementsUserRoleCreate, Optional
) ->
    Path = [
        <<"v2">>,
        <<"elements">>,
        ProjId,
        EnvId,
        <<"config">>,
        ElementsConfigId,
        <<"data">>,
        <<"users">>,
        UserId,
        <<"roles">>
    ],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiElementsUserRoleCreate}, Optional).

%% @doc Create user
%% Creates a new user inside the Permit.io system, from that point forward you may run
%% permission checks on that user.  If the user is already created: will return 200 instead of
%% 201, and will return the existing user object in the response body.
-spec elements_create_user(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_elements_user_create:openapi_elements_user_create()
) -> openapi_utils:result().
elements_create_user(Ctx, ProjId, EnvId, ElementsConfigId, OpenapiElementsUserCreate) ->
    elements_create_user(Ctx, ProjId, EnvId, ElementsConfigId, OpenapiElementsUserCreate, #{}).

-spec elements_create_user(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_elements_user_create:openapi_elements_user_create(),
    openapi_utils:options()
) -> openapi_utils:result().
elements_create_user(Ctx, ProjId, EnvId, ElementsConfigId, OpenapiElementsUserCreate, Optional) ->
    Path = [
        <<"v2">>,
        <<"elements">>,
        ProjId,
        EnvId,
        <<"config">>,
        ElementsConfigId,
        <<"data">>,
        <<"users">>
    ],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiElementsUserCreate}, Optional).

%% @doc Delete user

-spec elements_delete_user(ctx:t(), binary(), binary(), binary(), binary()) ->
    openapi_utils:result().
elements_delete_user(Ctx, ProjId, EnvId, ElementsConfigId, UserId) ->
    elements_delete_user(Ctx, ProjId, EnvId, ElementsConfigId, UserId, #{}).

-spec elements_delete_user(
    ctx:t(), binary(), binary(), binary(), binary(), openapi_utils:options()
) -> openapi_utils:result().
elements_delete_user(Ctx, ProjId, EnvId, ElementsConfigId, UserId, Optional) ->
    Path = [
        <<"v2">>,
        <<"elements">>,
        ProjId,
        EnvId,
        <<"config">>,
        ElementsConfigId,
        <<"data">>,
        <<"users">>,
        UserId
    ],
    openapi_utils:request(Ctx, delete, Path, #{}, Optional).

%% @doc List roles
%% Lists all the users defined within an environment.
-spec elements_list_roles(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
elements_list_roles(Ctx, ProjId, EnvId, ElementsConfigId) ->
    elements_list_roles(Ctx, ProjId, EnvId, ElementsConfigId, #{}).

-spec elements_list_roles(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
elements_list_roles(Ctx, ProjId, EnvId, ElementsConfigId, Optional) ->
    Path = [
        <<"v2">>,
        <<"elements">>,
        ProjId,
        EnvId,
        <<"config">>,
        ElementsConfigId,
        <<"data">>,
        <<"roles">>
    ],
    openapi_utils:request(
        Ctx, get, Path, #{params => ['search', 'page', 'per_page']}, Optional
    ).

%% @doc List users
%% Lists all the users defined within an environment.
-spec elements_list_users(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
elements_list_users(Ctx, ProjId, EnvId, ElementsConfigId) ->
    elements_list_users(Ctx, ProjId, EnvId, ElementsConfigId, #{}).

-spec elements_list_users(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
elements_list_users(Ctx, ProjId, EnvId, ElementsConfigId, Optional) ->
    Path = [
        <<"v2">>,
        <<"elements">>,
        ProjId,
        EnvId,
        <<"config">>,
        ElementsConfigId,
        <<"data">>,
        <<"users">>
    ],
    openapi_utils:request(
        Ctx, get, Path, #{params => ['search', 'page', 'per_page']}, Optional
    ).

%% @doc Unassign role from user
%% Unassigns the role from the user within the tenant.  The tenant defines the scope of the
%% assignment. In other words, the role is effective only within the tenant.  If the role is not
%% actually assigned, will return 404.
-spec elements_unassign_role_from_user(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    binary(),
    openapi_elements_user_role_remove:openapi_elements_user_role_remove()
) -> openapi_utils:result().
elements_unassign_role_from_user(
    Ctx, ProjId, EnvId, ElementsConfigId, UserId, OpenapiElementsUserRoleRemove
) ->
    elements_unassign_role_from_user(
        Ctx, ProjId, EnvId, ElementsConfigId, UserId, OpenapiElementsUserRoleRemove, #{}
    ).

-spec elements_unassign_role_from_user(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    binary(),
    openapi_elements_user_role_remove:openapi_elements_user_role_remove(),
    openapi_utils:options()
) -> openapi_utils:result().
elements_unassign_role_from_user(
    Ctx, ProjId, EnvId, ElementsConfigId, UserId, OpenapiElementsUserRoleRemove, Optional
) ->
    Path = [
        <<"v2">>,
        <<"elements">>,
        ProjId,
        EnvId,
        <<"config">>,
        ElementsConfigId,
        <<"data">>,
        <<"users">>,
        UserId,
        <<"roles">>
    ],
    openapi_utils:request(
        Ctx, delete, Path, #{body => OpenapiElementsUserRoleRemove}, Optional
    ).

%% @doc Set Config Active
%% Updates the embed_config.
-spec set_config_active(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
set_config_active(Ctx, ElementsConfigId, ProjId, EnvId) ->
    set_config_active(Ctx, ElementsConfigId, ProjId, EnvId, #{}).

-spec set_config_active(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
set_config_active(Ctx, ElementsConfigId, ProjId, EnvId, Optional) ->
    Path = [
        <<"v2">>,
        <<"elements">>,
        ProjId,
        EnvId,
        <<"config">>,
        ElementsConfigId,
        <<"data">>,
        <<"active">>
    ],
    openapi_utils:request(Ctx, post, Path, #{}, Optional).
