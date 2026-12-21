-module(openapi_instructions_api).

-export([list_language_instructions/3, list_language_instructions/4]).

%% @doc List Language Instructions
%% Lists pending organization invites
-spec list_language_instructions(ctx:t(), binary(), binary()) -> openapi_utils:result().
list_language_instructions(Ctx, ProjId, EnvId) ->
    list_language_instructions(Ctx, ProjId, EnvId, #{}).

-spec list_language_instructions(ctx:t(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
list_language_instructions(Ctx, ProjId, EnvId, Optional) ->
    Path = [<<"v2">>, ProjId, EnvId, <<"get_instructions">>],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).
