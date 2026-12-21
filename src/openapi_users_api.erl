-module(openapi_users_api).

-export([
    assign_role_to_user/5, assign_role_to_user/6,
    create_user/4, create_user/5,
    delete_user/4, delete_user/5,
    get_user/4, get_user/5,
    list_users/3, list_users/4,
    replace_user/5, replace_user/6,
    unassign_role_from_user/5, unassign_role_from_user/6,
    update_user/5, update_user/6
]).

%% @doc Assign Role To User
%% Assigns a role to the user within the tenant.  The tenant defines the scope of the
%% assignment. In other words, the role is effective only within the tenant.
-spec assign_role_to_user(
    ctx:t(), binary(), binary(), binary(), openapi_user_role_create:openapi_user_role_create()
) -> openapi_utils:result().
assign_role_to_user(Ctx, ProjId, EnvId, UserId, OpenapiUserRoleCreate) ->
    assign_role_to_user(Ctx, ProjId, EnvId, UserId, OpenapiUserRoleCreate, #{}).

-spec assign_role_to_user(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_user_role_create:openapi_user_role_create(),
    openapi_utils:options()
) -> openapi_utils:result().
assign_role_to_user(Ctx, ProjId, EnvId, UserId, OpenapiUserRoleCreate, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"users">>, UserId, <<"roles">>],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiUserRoleCreate}, Optional).

%% @doc Create User
%% Creates a new user inside the Permit.io system, from that point forward you may run
%% permission checks on that user.  If the user is already created: will return 200 instead of
%% 201, and will return the existing user object in the response body.
-spec create_user(ctx:t(), binary(), binary(), openapi_user_create:openapi_user_create()) ->
    openapi_utils:result().
create_user(Ctx, ProjId, EnvId, OpenapiUserCreate) ->
    create_user(Ctx, ProjId, EnvId, OpenapiUserCreate, #{}).

-spec create_user(
    ctx:t(),
    binary(),
    binary(),
    openapi_user_create:openapi_user_create(),
    openapi_utils:options()
) -> openapi_utils:result().
create_user(Ctx, ProjId, EnvId, OpenapiUserCreate, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"users">>],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiUserCreate}, Optional).

%% @doc Delete User
%% Deletes the user and all its related data.
-spec delete_user(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
delete_user(Ctx, ProjId, EnvId, UserId) ->
    delete_user(Ctx, ProjId, EnvId, UserId, #{}).

-spec delete_user(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
delete_user(Ctx, ProjId, EnvId, UserId, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"users">>, UserId],
    openapi_utils:request(Ctx, delete, Path, #{}, Optional).

%% @doc Get User
%% Gets a user, if such user exists. Otherwise returns 404.
-spec get_user(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
get_user(Ctx, ProjId, EnvId, UserId) ->
    get_user(Ctx, ProjId, EnvId, UserId, #{}).

-spec get_user(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
get_user(Ctx, ProjId, EnvId, UserId, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"users">>, UserId],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc List Users
%% Lists all the users defined within an environment.
-spec list_users(ctx:t(), binary(), binary()) -> openapi_utils:result().
list_users(Ctx, ProjId, EnvId) ->
    list_users(Ctx, ProjId, EnvId, #{}).

-spec list_users(ctx:t(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
list_users(Ctx, ProjId, EnvId, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"users">>],
    openapi_utils:request(
        Ctx, get, Path, #{params => ['search', 'page', 'per_page']}, Optional
    ).

%% @doc Replace User

-spec replace_user(
    ctx:t(), binary(), binary(), binary(), openapi_user_create:openapi_user_create()
) -> openapi_utils:result().
replace_user(Ctx, ProjId, EnvId, UserId, OpenapiUserCreate) ->
    replace_user(Ctx, ProjId, EnvId, UserId, OpenapiUserCreate, #{}).

-spec replace_user(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_user_create:openapi_user_create(),
    openapi_utils:options()
) -> openapi_utils:result().
replace_user(Ctx, ProjId, EnvId, UserId, OpenapiUserCreate, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"users">>, UserId],
    openapi_utils:request(Ctx, put, Path, #{body => OpenapiUserCreate}, Optional).

%% @doc Unassign Role From User
%% Unassigns the role from the user within the tenant.  The tenant defines the scope of the
%% assignment. In other words, the role is effective only within the tenant.  If the role is not
%% actually assigned, will return 404.
-spec unassign_role_from_user(
    ctx:t(), binary(), binary(), binary(), openapi_user_role_remove:openapi_user_role_remove()
) -> openapi_utils:result().
unassign_role_from_user(Ctx, ProjId, EnvId, UserId, OpenapiUserRoleRemove) ->
    unassign_role_from_user(Ctx, ProjId, EnvId, UserId, OpenapiUserRoleRemove, #{}).

-spec unassign_role_from_user(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_user_role_remove:openapi_user_role_remove(),
    openapi_utils:options()
) -> openapi_utils:result().
unassign_role_from_user(Ctx, ProjId, EnvId, UserId, OpenapiUserRoleRemove, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"users">>, UserId, <<"roles">>],
    openapi_utils:request(Ctx, delete, Path, #{body => OpenapiUserRoleRemove}, Optional).

%% @doc Update User
%% Partially updates the user definition. Fields that will be provided will be completely
%% overwritten.
-spec update_user(
    ctx:t(), binary(), binary(), binary(), openapi_user_update:openapi_user_update()
) ->
    openapi_utils:result().
update_user(Ctx, ProjId, EnvId, UserId, OpenapiUserUpdate) ->
    update_user(Ctx, ProjId, EnvId, UserId, OpenapiUserUpdate, #{}).

-spec update_user(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_user_update:openapi_user_update(),
    openapi_utils:options()
) -> openapi_utils:result().
update_user(Ctx, ProjId, EnvId, UserId, OpenapiUserUpdate, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"users">>, UserId],
    openapi_utils:request(Ctx, patch, Path, #{body => OpenapiUserUpdate}, Optional).
