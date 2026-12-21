-module(openapi_resource_actions_api).

-export([
    create_resource_action/5, create_resource_action/6,
    delete_resource_action/5, delete_resource_action/6,
    get_resource_action/5, get_resource_action/6,
    list_resource_actions/4, list_resource_actions/5,
    update_resource_action/6, update_resource_action/7
]).

%% @doc Create Resource Action
%% Creates a new action that can affect the resource.
-spec create_resource_action(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_resource_action_create:openapi_resource_action_create()
) -> openapi_utils:result().
create_resource_action(Ctx, ProjId, EnvId, ResourceId, OpenapiResourceActionCreate) ->
    create_resource_action(Ctx, ProjId, EnvId, ResourceId, OpenapiResourceActionCreate, #{}).

-spec create_resource_action(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_resource_action_create:openapi_resource_action_create(),
    openapi_utils:options()
) -> openapi_utils:result().
create_resource_action(Ctx, ProjId, EnvId, ResourceId, OpenapiResourceActionCreate, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"resources">>, ResourceId, <<"actions">>],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiResourceActionCreate}, Optional).

%% @doc Delete Resource Action
%% Deletes the action and all its related data. This includes any permissions granted to perform
%% the action.
-spec delete_resource_action(ctx:t(), binary(), binary(), binary(), binary()) ->
    openapi_utils:result().
delete_resource_action(Ctx, ProjId, EnvId, ResourceId, ActionId) ->
    delete_resource_action(Ctx, ProjId, EnvId, ResourceId, ActionId, #{}).

-spec delete_resource_action(
    ctx:t(), binary(), binary(), binary(), binary(), openapi_utils:options()
) -> openapi_utils:result().
delete_resource_action(Ctx, ProjId, EnvId, ResourceId, ActionId, Optional) ->
    Path = [
        <<"v2">>,
        <<"schema">>,
        ProjId,
        EnvId,
        <<"resources">>,
        ResourceId,
        <<"actions">>,
        ActionId
    ],
    openapi_utils:request(Ctx, delete, Path, #{}, Optional).

%% @doc Get Resource Action
%% Gets a single action defined on the resource, if such action exists.
-spec get_resource_action(ctx:t(), binary(), binary(), binary(), binary()) ->
    openapi_utils:result().
get_resource_action(Ctx, ProjId, EnvId, ResourceId, ActionId) ->
    get_resource_action(Ctx, ProjId, EnvId, ResourceId, ActionId, #{}).

-spec get_resource_action(
    ctx:t(), binary(), binary(), binary(), binary(), openapi_utils:options()
) ->
    openapi_utils:result().
get_resource_action(Ctx, ProjId, EnvId, ResourceId, ActionId, Optional) ->
    Path = [
        <<"v2">>,
        <<"schema">>,
        ProjId,
        EnvId,
        <<"resources">>,
        ResourceId,
        <<"actions">>,
        ActionId
    ],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc List Resource Actions
%% Lists all the actions defined on the resource.
-spec list_resource_actions(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
list_resource_actions(Ctx, ProjId, EnvId, ResourceId) ->
    list_resource_actions(Ctx, ProjId, EnvId, ResourceId, #{}).

-spec list_resource_actions(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
list_resource_actions(Ctx, ProjId, EnvId, ResourceId, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"resources">>, ResourceId, <<"actions">>],
    openapi_utils:request(Ctx, get, Path, #{params => ['page', 'per_page']}, Optional).

%% @doc Update Resource Action
%% Partially updates the action defined on a resource. Fields that will be provided will be
%% completely overwritten.
-spec update_resource_action(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    binary(),
    openapi_resource_action_update:openapi_resource_action_update()
) -> openapi_utils:result().
update_resource_action(Ctx, ProjId, EnvId, ResourceId, ActionId, OpenapiResourceActionUpdate) ->
    update_resource_action(
        Ctx, ProjId, EnvId, ResourceId, ActionId, OpenapiResourceActionUpdate, #{}
    ).

-spec update_resource_action(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    binary(),
    openapi_resource_action_update:openapi_resource_action_update(),
    openapi_utils:options()
) -> openapi_utils:result().
update_resource_action(
    Ctx, ProjId, EnvId, ResourceId, ActionId, OpenapiResourceActionUpdate, Optional
) ->
    Path = [
        <<"v2">>,
        <<"schema">>,
        ProjId,
        EnvId,
        <<"resources">>,
        ResourceId,
        <<"actions">>,
        ActionId
    ],
    openapi_utils:request(Ctx, patch, Path, #{body => OpenapiResourceActionUpdate}, Optional).
