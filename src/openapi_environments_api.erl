-module(openapi_environments_api).

-export([
    create_environment/3, create_environment/4,
    delete_environment/3, delete_environment/4,
    get_environment/3, get_environment/4,
    list_environments/2, list_environments/3,
    stats_environments/3, stats_environments/4,
    update_environment/4, update_environment/5
]).

%% @doc Create Environment
%% Creates a new environment under a given project.
-spec create_environment(
    ctx:t(), binary(), openapi_environment_create:openapi_environment_create()
) -> openapi_utils:result().
create_environment(Ctx, ProjId, OpenapiEnvironmentCreate) ->
    create_environment(Ctx, ProjId, OpenapiEnvironmentCreate, #{}).

-spec create_environment(
    ctx:t(),
    binary(),
    openapi_environment_create:openapi_environment_create(),
    openapi_utils:options()
) -> openapi_utils:result().
create_environment(Ctx, ProjId, OpenapiEnvironmentCreate, Optional) ->
    Path = [<<"v2">>, <<"projects">>, ProjId, <<"envs">>],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiEnvironmentCreate}, Optional).

%% @doc Delete Environment
%% Deletes an environment and all its related data.
-spec delete_environment(ctx:t(), binary(), binary()) -> openapi_utils:result().
delete_environment(Ctx, ProjId, EnvId) ->
    delete_environment(Ctx, ProjId, EnvId, #{}).

-spec delete_environment(ctx:t(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
delete_environment(Ctx, ProjId, EnvId, Optional) ->
    Path = [<<"v2">>, <<"projects">>, ProjId, <<"envs">>, EnvId],
    openapi_utils:request(Ctx, delete, Path, #{}, Optional).

%% @doc Get Environment
%% Gets a single environment matching the given env_id, if such environment exists.
-spec get_environment(ctx:t(), binary(), binary()) -> openapi_utils:result().
get_environment(Ctx, ProjId, EnvId) ->
    get_environment(Ctx, ProjId, EnvId, #{}).

-spec get_environment(ctx:t(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
get_environment(Ctx, ProjId, EnvId, Optional) ->
    Path = [<<"v2">>, <<"projects">>, ProjId, <<"envs">>, EnvId],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc List Environments
%% Lists all the environments under a given project.
-spec list_environments(ctx:t(), binary()) -> openapi_utils:result().
list_environments(Ctx, ProjId) ->
    list_environments(Ctx, ProjId, #{}).

-spec list_environments(ctx:t(), binary(), openapi_utils:options()) -> openapi_utils:result().
list_environments(Ctx, ProjId, Optional) ->
    Path = [<<"v2">>, <<"projects">>, ProjId, <<"envs">>],
    openapi_utils:request(Ctx, get, Path, #{params => ['page', 'per_page']}, Optional).

%% @doc Stats Environments

-spec stats_environments(ctx:t(), binary(), binary()) -> openapi_utils:result().
stats_environments(Ctx, ProjId, EnvId) ->
    stats_environments(Ctx, ProjId, EnvId, #{}).

-spec stats_environments(ctx:t(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
stats_environments(Ctx, ProjId, EnvId, Optional) ->
    Path = [<<"v2">>, <<"projects">>, ProjId, <<"envs">>, EnvId, <<"stats">>],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc Update Environment
%% Updates the environment.
-spec update_environment(
    ctx:t(), binary(), binary(), openapi_environment_update:openapi_environment_update()
) -> openapi_utils:result().
update_environment(Ctx, ProjId, EnvId, OpenapiEnvironmentUpdate) ->
    update_environment(Ctx, ProjId, EnvId, OpenapiEnvironmentUpdate, #{}).

-spec update_environment(
    ctx:t(),
    binary(),
    binary(),
    openapi_environment_update:openapi_environment_update(),
    openapi_utils:options()
) -> openapi_utils:result().
update_environment(Ctx, ProjId, EnvId, OpenapiEnvironmentUpdate, Optional) ->
    Path = [<<"v2">>, <<"projects">>, ProjId, <<"envs">>, EnvId],
    openapi_utils:request(Ctx, patch, Path, #{body => OpenapiEnvironmentUpdate}, Optional).
