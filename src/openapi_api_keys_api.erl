-module(openapi_api_keys_api).

-export([
    create_api_key/2, create_api_key/3,
    delete_api_key/2, delete_api_key/3,
    get_api_key/2, get_api_key/3,
    get_api_key_scope/1, get_api_key_scope/2,
    get_environment_api_key/3, get_environment_api_key/4,
    list_api_keys/1, list_api_keys/2
]).

%% @doc Create Api Key
%% Creates a new api_key under the active organization.
-spec create_api_key(ctx:t(), openapi_api_key_create:openapi_api_key_create()) ->
    openapi_utils:result().
create_api_key(Ctx, OpenapiApiKeyCreate) ->
    create_api_key(Ctx, OpenapiApiKeyCreate, #{}).

-spec create_api_key(
    ctx:t(), openapi_api_key_create:openapi_api_key_create(), openapi_utils:options()
) -> openapi_utils:result().
create_api_key(Ctx, OpenapiApiKeyCreate, Optional) ->
    Path = [<<"v2">>, <<"api-key">>],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiApiKeyCreate}, Optional).

%% @doc Delete Api Key
%% Deletes the api_key and all its related data.
-spec delete_api_key(ctx:t(), binary()) -> openapi_utils:result().
delete_api_key(Ctx, ApiKeyId) ->
    delete_api_key(Ctx, ApiKeyId, #{}).

-spec delete_api_key(ctx:t(), binary(), openapi_utils:options()) -> openapi_utils:result().
delete_api_key(Ctx, ApiKeyId, Optional) ->
    Path = [<<"v2">>, <<"api-key">>, ApiKeyId],
    openapi_utils:request(Ctx, delete, Path, #{}, Optional).

%% @doc Get Api Key
%% Gets a single api_key matching the given api_key_id, if such api_key exists.
-spec get_api_key(ctx:t(), binary()) -> openapi_utils:result().
get_api_key(Ctx, ApiKeyId) ->
    get_api_key(Ctx, ApiKeyId, #{}).

-spec get_api_key(ctx:t(), binary(), openapi_utils:options()) -> openapi_utils:result().
get_api_key(Ctx, ApiKeyId, Optional) ->
    Path = [<<"v2">>, <<"api-key">>, ApiKeyId],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc Get Api Key Scope

-spec get_api_key_scope(ctx:t()) -> openapi_utils:result().
get_api_key_scope(Ctx) ->
    get_api_key_scope(Ctx, #{}).

-spec get_api_key_scope(ctx:t(), openapi_utils:options()) -> openapi_utils:result().
get_api_key_scope(Ctx, Optional) ->
    Path = [<<"v2">>, <<"api-key">>, <<"scope">>],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc Get Environment Api Key

-spec get_environment_api_key(ctx:t(), binary(), binary()) -> openapi_utils:result().
get_environment_api_key(Ctx, ProjId, EnvId) ->
    get_environment_api_key(Ctx, ProjId, EnvId, #{}).

-spec get_environment_api_key(ctx:t(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
get_environment_api_key(Ctx, ProjId, EnvId, Optional) ->
    Path = [<<"v2">>, <<"api-key">>, ProjId, EnvId],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc List Api Keys
%% Lists all the api_keys under the active organization.
-spec list_api_keys(ctx:t()) -> openapi_utils:result().
list_api_keys(Ctx) ->
    list_api_keys(Ctx, #{}).

-spec list_api_keys(ctx:t(), openapi_utils:options()) -> openapi_utils:result().
list_api_keys(Ctx, Optional) ->
    Path = [<<"v2">>, <<"api-key">>],
    openapi_utils:request(Ctx, get, Path, #{params => ['page', 'per_page']}, Optional).
