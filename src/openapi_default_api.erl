-module(openapi_default_api).

-export([
    dummy/1, dummy/2,
    dummy_db/1, dummy_db/2,
    get_organization_v2_stress_db_organization_get/1,
    get_organization_v2_stress_db_organization_get/2,
    get_organization_with_authn/1, get_organization_with_authn/2,
    get_organization_with_authz/1, get_organization_with_authz/2
]).

%% @doc Dummy

-spec dummy(ctx:t()) -> openapi_utils:result().
dummy(Ctx) ->
    dummy(Ctx, #{}).

-spec dummy(ctx:t(), openapi_utils:options()) -> openapi_utils:result().
dummy(Ctx, Optional) ->
    Path = [<<"v2">>, <<"stress">>, <<"dummy">>],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc Dummy Db

-spec dummy_db(ctx:t()) -> openapi_utils:result().
dummy_db(Ctx) ->
    dummy_db(Ctx, #{}).

-spec dummy_db(ctx:t(), openapi_utils:options()) -> openapi_utils:result().
dummy_db(Ctx, Optional) ->
    Path = [<<"v2">>, <<"stress">>, <<"db">>, <<"dummy">>],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc Get Organization

-spec get_organization_v2_stress_db_organization_get(ctx:t()) -> openapi_utils:result().
get_organization_v2_stress_db_organization_get(Ctx) ->
    get_organization_v2_stress_db_organization_get(Ctx, #{}).

-spec get_organization_v2_stress_db_organization_get(ctx:t(), openapi_utils:options()) ->
    openapi_utils:result().
get_organization_v2_stress_db_organization_get(Ctx, Optional) ->
    Path = [<<"v2">>, <<"stress">>, <<"db">>, <<"organization">>],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc Get Organization With Authn

-spec get_organization_with_authn(ctx:t()) -> openapi_utils:result().
get_organization_with_authn(Ctx) ->
    get_organization_with_authn(Ctx, #{}).

-spec get_organization_with_authn(ctx:t(), openapi_utils:options()) -> openapi_utils:result().
get_organization_with_authn(Ctx, Optional) ->
    Path = [<<"v2">>, <<"stress">>, <<"db">>, <<"organization_auth">>],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc Get Organization With Authz

-spec get_organization_with_authz(ctx:t()) -> openapi_utils:result().
get_organization_with_authz(Ctx) ->
    get_organization_with_authz(Ctx, #{}).

-spec get_organization_with_authz(ctx:t(), openapi_utils:options()) -> openapi_utils:result().
get_organization_with_authz(Ctx, Optional) ->
    Path = [<<"v2">>, <<"stress">>, <<"db">>, <<"organization_authz">>],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).
