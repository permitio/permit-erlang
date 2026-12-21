-module(openapi_policy_api).

-export([
    get_opal_data_sources/1, get_opal_data_sources/2,
    get_opal_data_sources_opal_data_config_get/1, get_opal_data_sources_opal_data_config_get/2
]).

%% @doc Get Opal Data Sources

-spec get_opal_data_sources(ctx:t()) -> openapi_utils:result().
get_opal_data_sources(Ctx) ->
    get_opal_data_sources(Ctx, #{}).

-spec get_opal_data_sources(ctx:t(), openapi_utils:options()) -> openapi_utils:result().
get_opal_data_sources(Ctx, Optional) ->
    Path = [<<"v2">>, <<"opal">>, <<"data">>, <<"config">>],
    openapi_utils:request(Ctx, get, Path, #{params => ['token']}, Optional).

%% @doc Get Opal Data Sources

-spec get_opal_data_sources_opal_data_config_get(ctx:t()) -> openapi_utils:result().
get_opal_data_sources_opal_data_config_get(Ctx) ->
    get_opal_data_sources_opal_data_config_get(Ctx, #{}).

-spec get_opal_data_sources_opal_data_config_get(ctx:t(), openapi_utils:options()) ->
    openapi_utils:result().
get_opal_data_sources_opal_data_config_get(Ctx, Optional) ->
    Path = [<<"opal">>, <<"data">>, <<"config">>],
    openapi_utils:request(Ctx, get, Path, #{params => ['token']}, Optional).
