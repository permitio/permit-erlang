-module(openapi_policy_decision_points_api).

-export([
    get_authenticating_pdp_config_values/2, get_authenticating_pdp_config_values/3,
    get_authenticating_pdp_config_values_legacy/1,
    get_authenticating_pdp_config_values_legacy/2,
    get_pdp_config_values/4, get_pdp_config_values/5,
    list_pdp_configs/3, list_pdp_configs/4,
    rotate_pdp_api_key/4, rotate_pdp_api_key/5
]).

%% @doc Get connected PDP configuration and push state
%% Gets the configuration values for the currently authenticated PDP container.  The PDP
%% authenticates with an API key scoped to a given Permit.io environment. The system identifies
%% the PDP via its API key and then returns all the configuration values required for the
%% container to run correctly.  The config values returned are considered \"overrides\", meaning
%% they are overriding any default values given to the container by the user.
-spec get_authenticating_pdp_config_values(
    ctx:t(), openapi_pdp_state_update:openapi_pdp_state_update()
) -> openapi_utils:result().
get_authenticating_pdp_config_values(Ctx, OpenapiPdpStateUpdate) ->
    get_authenticating_pdp_config_values(Ctx, OpenapiPdpStateUpdate, #{}).

-spec get_authenticating_pdp_config_values(
    ctx:t(), openapi_pdp_state_update:openapi_pdp_state_update(), openapi_utils:options()
) -> openapi_utils:result().
get_authenticating_pdp_config_values(Ctx, OpenapiPdpStateUpdate, Optional) ->
    Path = [<<"v2">>, <<"pdps">>, <<"me">>, <<"config">>],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiPdpStateUpdate}, Optional).

%% @doc Get connected PDP configuration
%% Gets the configuration values for the currently authenticated PDP container.  The PDP
%% authenticates with an API key scoped to a given Permit.io environment. The system identifies
%% the PDP via its API key and then returns all the configuration values required for the
%% container to run correctly.  The config values returned are considered \"overrides\", meaning
%% they are overriding any default values given to the container by the user.
-spec get_authenticating_pdp_config_values_legacy(ctx:t()) -> openapi_utils:result().
get_authenticating_pdp_config_values_legacy(Ctx) ->
    get_authenticating_pdp_config_values_legacy(Ctx, #{}).

-spec get_authenticating_pdp_config_values_legacy(ctx:t(), openapi_utils:options()) ->
    openapi_utils:result().
get_authenticating_pdp_config_values_legacy(Ctx, Optional) ->
    Path = [<<"v2">>, <<"pdps">>, <<"me">>, <<"config">>],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc Get PDP configuration
%% Gets the configuration values for the PDP container with id `pdp_id`.  The config values
%% returned are considered \"overrides\", meaning they are overriding any default values given
%% to the container by the user.
-spec get_pdp_config_values(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
get_pdp_config_values(Ctx, ProjId, EnvId, PdpId) ->
    get_pdp_config_values(Ctx, ProjId, EnvId, PdpId, #{}).

-spec get_pdp_config_values(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
get_pdp_config_values(Ctx, ProjId, EnvId, PdpId, Optional) ->
    Path = [<<"v2">>, <<"pdps">>, ProjId, EnvId, <<"configs">>, PdpId, <<"values">>],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc List PDP configurations

-spec list_pdp_configs(ctx:t(), binary(), binary()) -> openapi_utils:result().
list_pdp_configs(Ctx, ProjId, EnvId) ->
    list_pdp_configs(Ctx, ProjId, EnvId, #{}).

-spec list_pdp_configs(ctx:t(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
list_pdp_configs(Ctx, ProjId, EnvId, Optional) ->
    Path = [<<"v2">>, <<"pdps">>, ProjId, EnvId, <<"configs">>],
    openapi_utils:request(Ctx, get, Path, #{params => ['page', 'per_page']}, Optional).

%% @doc Rotate PDP API Key
%% Rotates the API key of the PDP container with id `pdp_id`.  The rotation of the API key
%% revokes the old API key and issues a new API key to the PDP.
-spec rotate_pdp_api_key(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
rotate_pdp_api_key(Ctx, ProjId, EnvId, PdpId) ->
    rotate_pdp_api_key(Ctx, ProjId, EnvId, PdpId, #{}).

-spec rotate_pdp_api_key(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
rotate_pdp_api_key(Ctx, ProjId, EnvId, PdpId, Optional) ->
    Path = [<<"v2">>, <<"pdps">>, ProjId, EnvId, <<"configs">>, PdpId, <<"rotate-api-key">>],
    openapi_utils:request(Ctx, post, Path, #{}, Optional).
