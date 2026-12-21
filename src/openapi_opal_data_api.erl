-module(openapi_opal_data_api).

-export([
    get_all_data/4, get_all_data/5,
    get_data_for_role/5, get_data_for_role/6,
    get_data_for_set_rule/6, get_data_for_set_rule/7,
    get_data_for_user/5, get_data_for_user/6
]).

%% @doc Get All Data

-spec get_all_data(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
get_all_data(Ctx, OrgId, ProjId, EnvId) ->
    get_all_data(Ctx, OrgId, ProjId, EnvId, #{}).

-spec get_all_data(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
get_all_data(Ctx, OrgId, ProjId, EnvId, Optional) ->
    Path = [<<"v2">>, <<"internal">>, <<"opal_data">>, OrgId, ProjId, EnvId],
    openapi_utils:request(Ctx, get, Path, #{params => ['__internal_update_cache']}, Optional).

%% @doc Get Data For Role

-spec get_data_for_role(ctx:t(), binary(), binary(), binary(), binary()) ->
    openapi_utils:result().
get_data_for_role(Ctx, OrgId, ProjId, EnvId, RoleId) ->
    get_data_for_role(Ctx, OrgId, ProjId, EnvId, RoleId, #{}).

-spec get_data_for_role(
    ctx:t(), binary(), binary(), binary(), binary(), openapi_utils:options()
) ->
    openapi_utils:result().
get_data_for_role(Ctx, OrgId, ProjId, EnvId, RoleId, Optional) ->
    Path = [
        <<"v2">>, <<"internal">>, <<"opal_data">>, OrgId, ProjId, EnvId, <<"roles">>, RoleId
    ],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc Get Data For Set Rule
%% return permission assignment data between user sets and resource sets (i.e: condition set
%% rules data)
-spec get_data_for_set_rule(ctx:t(), binary(), binary(), binary(), binary(), binary()) ->
    openapi_utils:result().
get_data_for_set_rule(Ctx, OrgId, ProjId, EnvId, UserSetId, ResourceSetId) ->
    get_data_for_set_rule(Ctx, OrgId, ProjId, EnvId, UserSetId, ResourceSetId, #{}).

-spec get_data_for_set_rule(
    ctx:t(), binary(), binary(), binary(), binary(), binary(), openapi_utils:options()
) -> openapi_utils:result().
get_data_for_set_rule(Ctx, OrgId, ProjId, EnvId, UserSetId, ResourceSetId, Optional) ->
    Path = [
        <<"v2">>,
        <<"internal">>,
        <<"opal_data">>,
        OrgId,
        ProjId,
        EnvId,
        <<"condition_set_rules">>,
        UserSetId,
        ResourceSetId
    ],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc Get Data For User

-spec get_data_for_user(ctx:t(), binary(), binary(), binary(), binary()) ->
    openapi_utils:result().
get_data_for_user(Ctx, OrgId, ProjId, EnvId, UserId) ->
    get_data_for_user(Ctx, OrgId, ProjId, EnvId, UserId, #{}).

-spec get_data_for_user(
    ctx:t(), binary(), binary(), binary(), binary(), openapi_utils:options()
) ->
    openapi_utils:result().
get_data_for_user(Ctx, OrgId, ProjId, EnvId, UserId, Optional) ->
    Path = [
        <<"v2">>, <<"internal">>, <<"opal_data">>, OrgId, ProjId, EnvId, <<"users">>, UserId
    ],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).
