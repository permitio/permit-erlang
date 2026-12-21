-module(openapi_elements_configs_api).

-export([
    create_elements_config/4, create_elements_config/5,
    delete_elements_config/4, delete_elements_config/5,
    get_elements_config/4, get_elements_config/5,
    get_elements_config_runtime/4, get_elements_config_runtime/5,
    get_elements_type_config/4, get_elements_type_config/5,
    list_elements_configs/3, list_elements_configs/4,
    update_elements_config/5, update_elements_config/6,
    update_elements_type_permissions/5, update_elements_type_permissions/6
]).

%% @doc Create Elements Config
%% Creates a new elements_config under the active organization.
-spec create_elements_config(
    ctx:t(), binary(), binary(), openapi_elements_config_create:openapi_elements_config_create()
) -> openapi_utils:result().
create_elements_config(Ctx, ProjId, EnvId, OpenapiElementsConfigCreate) ->
    create_elements_config(Ctx, ProjId, EnvId, OpenapiElementsConfigCreate, #{}).

-spec create_elements_config(
    ctx:t(),
    binary(),
    binary(),
    openapi_elements_config_create:openapi_elements_config_create(),
    openapi_utils:options()
) -> openapi_utils:result().
create_elements_config(Ctx, ProjId, EnvId, OpenapiElementsConfigCreate, Optional) ->
    Path = [<<"v2">>, <<"elements">>, ProjId, EnvId, <<"config">>],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiElementsConfigCreate}, Optional).

%% @doc Delete Elements Config
%% Deletes the elements_config and all its related data.
-spec delete_elements_config(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
delete_elements_config(Ctx, ElementsConfigId, ProjId, EnvId) ->
    delete_elements_config(Ctx, ElementsConfigId, ProjId, EnvId, #{}).

-spec delete_elements_config(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
delete_elements_config(Ctx, ElementsConfigId, ProjId, EnvId, Optional) ->
    Path = [<<"v2">>, <<"elements">>, ProjId, EnvId, ElementsConfigId],
    openapi_utils:request(Ctx, delete, Path, #{}, Optional).

%% @doc Get Elements Config
%% Gets a single elements_config matching the given elements_config_id, if such elements_config
%% exists.
-spec get_elements_config(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
get_elements_config(Ctx, ProjId, EnvId, ElementsConfigId) ->
    get_elements_config(Ctx, ProjId, EnvId, ElementsConfigId, #{}).

-spec get_elements_config(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
get_elements_config(Ctx, ProjId, EnvId, ElementsConfigId, Optional) ->
    Path = [<<"v2">>, <<"elements">>, ProjId, EnvId, <<"config">>, ElementsConfigId],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc Get Elements Config Runtime
%% Gets a single elements_config matching the given elements_config_id, if such elements_config
%% exists.
-spec get_elements_config_runtime(ctx:t(), binary(), binary(), binary()) ->
    openapi_utils:result().
get_elements_config_runtime(Ctx, ProjId, EnvId, ElementsConfigId) ->
    get_elements_config_runtime(Ctx, ProjId, EnvId, ElementsConfigId, #{}).

-spec get_elements_config_runtime(
    ctx:t(), binary(), binary(), binary(), openapi_utils:options()
) ->
    openapi_utils:result().
get_elements_config_runtime(Ctx, ProjId, EnvId, ElementsConfigId, Optional) ->
    Path = [
        <<"v2">>, <<"elements">>, ProjId, EnvId, <<"config">>, ElementsConfigId, <<"runtime">>
    ],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc Get Elements Type Config

-spec get_elements_type_config(
    ctx:t(), binary(), binary(), openapi_elements_type:openapi_elements_type()
) -> openapi_utils:result().
get_elements_type_config(Ctx, ProjId, EnvId, ElementType) ->
    get_elements_type_config(Ctx, ProjId, EnvId, ElementType, #{}).

-spec get_elements_type_config(
    ctx:t(),
    binary(),
    binary(),
    openapi_elements_type:openapi_elements_type(),
    openapi_utils:options()
) -> openapi_utils:result().
get_elements_type_config(Ctx, ProjId, EnvId, ElementType, Optional) ->
    Path = [<<"v2">>, <<"elements">>, ProjId, EnvId, ElementType],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc List Elements Configs
%% Lists all the elements_configs under the active organization.
-spec list_elements_configs(ctx:t(), binary(), binary()) -> openapi_utils:result().
list_elements_configs(Ctx, ProjId, EnvId) ->
    list_elements_configs(Ctx, ProjId, EnvId, #{}).

-spec list_elements_configs(ctx:t(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
list_elements_configs(Ctx, ProjId, EnvId, Optional) ->
    Path = [<<"v2">>, <<"elements">>, ProjId, EnvId, <<"config">>],
    openapi_utils:request(Ctx, get, Path, #{params => ['page', 'per_page']}, Optional).

%% @doc Update Elements Config
%% Updates the elements_config.
-spec update_elements_config(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_elements_config_update:openapi_elements_config_update()
) -> openapi_utils:result().
update_elements_config(Ctx, ElementsConfigId, ProjId, EnvId, OpenapiElementsConfigUpdate) ->
    update_elements_config(
        Ctx, ElementsConfigId, ProjId, EnvId, OpenapiElementsConfigUpdate, #{}
    ).

-spec update_elements_config(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_elements_config_update:openapi_elements_config_update(),
    openapi_utils:options()
) -> openapi_utils:result().
update_elements_config(
    Ctx, ElementsConfigId, ProjId, EnvId, OpenapiElementsConfigUpdate, Optional
) ->
    Path = [<<"v2">>, <<"elements">>, ProjId, EnvId, <<"config">>, ElementsConfigId],
    openapi_utils:request(Ctx, patch, Path, #{body => OpenapiElementsConfigUpdate}, Optional).

%% @doc Update Elements Type Permissions

-spec update_elements_type_permissions(
    ctx:t(),
    openapi_elements_type:openapi_elements_type(),
    binary(),
    binary(),
    openapi_elements_env_type_update:openapi_elements_env_type_update()
) -> openapi_utils:result().
update_elements_type_permissions(Ctx, ElementType, ProjId, EnvId, OpenapiElementsEnvTypeUpdate) ->
    update_elements_type_permissions(
        Ctx, ElementType, ProjId, EnvId, OpenapiElementsEnvTypeUpdate, #{}
    ).

-spec update_elements_type_permissions(
    ctx:t(),
    openapi_elements_type:openapi_elements_type(),
    binary(),
    binary(),
    openapi_elements_env_type_update:openapi_elements_env_type_update(),
    openapi_utils:options()
) -> openapi_utils:result().
update_elements_type_permissions(
    Ctx, ElementType, ProjId, EnvId, OpenapiElementsEnvTypeUpdate, Optional
) ->
    Path = [<<"v2">>, <<"elements">>, ProjId, EnvId, ElementType],
    openapi_utils:request(Ctx, patch, Path, #{body => OpenapiElementsEnvTypeUpdate}, Optional).
