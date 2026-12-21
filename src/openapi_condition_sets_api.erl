-module(openapi_condition_sets_api).

-export([
    create_condition_set/4, create_condition_set/5,
    delete_condition_set/4, delete_condition_set/5,
    get_condition_set/4, get_condition_set/5,
    list_condition_sets/3, list_condition_sets/4,
    update_condition_set/5, update_condition_set/6
]).

%% @doc Create Condition Set
%% Creates a new condition set (can be either a user set or a resource set).
-spec create_condition_set(
    ctx:t(), binary(), binary(), openapi_condition_set_create:openapi_condition_set_create()
) -> openapi_utils:result().
create_condition_set(Ctx, ProjId, EnvId, OpenapiConditionSetCreate) ->
    create_condition_set(Ctx, ProjId, EnvId, OpenapiConditionSetCreate, #{}).

-spec create_condition_set(
    ctx:t(),
    binary(),
    binary(),
    openapi_condition_set_create:openapi_condition_set_create(),
    openapi_utils:options()
) -> openapi_utils:result().
create_condition_set(Ctx, ProjId, EnvId, OpenapiConditionSetCreate, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"condition_sets">>],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiConditionSetCreate}, Optional).

%% @doc Delete Condition Set
%% Deletes a condition set and all its related data. This includes any permissions granted to
%% said condition set (i.e: any matching condition set rules).
-spec delete_condition_set(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
delete_condition_set(Ctx, ProjId, EnvId, ConditionSetId) ->
    delete_condition_set(Ctx, ProjId, EnvId, ConditionSetId, #{}).

-spec delete_condition_set(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
delete_condition_set(Ctx, ProjId, EnvId, ConditionSetId, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"condition_sets">>, ConditionSetId],
    openapi_utils:request(Ctx, delete, Path, #{}, Optional).

%% @doc Get Condition Set
%% Gets a single condition set, if such condition set exists.
-spec get_condition_set(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
get_condition_set(Ctx, ProjId, EnvId, ConditionSetId) ->
    get_condition_set(Ctx, ProjId, EnvId, ConditionSetId, #{}).

-spec get_condition_set(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
get_condition_set(Ctx, ProjId, EnvId, ConditionSetId, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"condition_sets">>, ConditionSetId],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc List Condition Sets
%% Lists all condition sets matching a filter.
-spec list_condition_sets(ctx:t(), binary(), binary()) -> openapi_utils:result().
list_condition_sets(Ctx, ProjId, EnvId) ->
    list_condition_sets(Ctx, ProjId, EnvId, #{}).

-spec list_condition_sets(ctx:t(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
list_condition_sets(Ctx, ProjId, EnvId, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"condition_sets">>],
    openapi_utils:request(Ctx, get, Path, #{params => ['type', 'page', 'per_page']}, Optional).

%% @doc Update Condition Set
%% Partially updates a condition set. Fields that will be provided will be completely
%% overwritten.
-spec update_condition_set(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_condition_set_update:openapi_condition_set_update()
) -> openapi_utils:result().
update_condition_set(Ctx, ProjId, EnvId, ConditionSetId, OpenapiConditionSetUpdate) ->
    update_condition_set(Ctx, ProjId, EnvId, ConditionSetId, OpenapiConditionSetUpdate, #{}).

-spec update_condition_set(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_condition_set_update:openapi_condition_set_update(),
    openapi_utils:options()
) -> openapi_utils:result().
update_condition_set(Ctx, ProjId, EnvId, ConditionSetId, OpenapiConditionSetUpdate, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"condition_sets">>, ConditionSetId],
    openapi_utils:request(Ctx, patch, Path, #{body => OpenapiConditionSetUpdate}, Optional).
