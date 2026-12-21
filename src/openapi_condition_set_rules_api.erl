-module(openapi_condition_set_rules_api).

-export([
    assign_set_permissions/4, assign_set_permissions/5,
    list_set_permissions/3, list_set_permissions/4,
    unassign_set_permissions/4, unassign_set_permissions/5
]).

%% @doc Assign Set Permissions
%% Grant permissions to a user set *on* a resource set.  If the permission is already granted,
%% it is skipped.
-spec assign_set_permissions(
    ctx:t(),
    binary(),
    binary(),
    openapi_condition_set_rule_create:openapi_condition_set_rule_create()
) -> openapi_utils:result().
assign_set_permissions(Ctx, ProjId, EnvId, OpenapiConditionSetRuleCreate) ->
    assign_set_permissions(Ctx, ProjId, EnvId, OpenapiConditionSetRuleCreate, #{}).

-spec assign_set_permissions(
    ctx:t(),
    binary(),
    binary(),
    openapi_condition_set_rule_create:openapi_condition_set_rule_create(),
    openapi_utils:options()
) -> openapi_utils:result().
assign_set_permissions(Ctx, ProjId, EnvId, OpenapiConditionSetRuleCreate, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"set_rules">>],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiConditionSetRuleCreate}, Optional).

%% @doc List Set Permissions
%% Lists the condition set rules matching the filter. - If the `user_set` filter is present,
%% will only return the permissions set of that user set. - If the `permission` filter is
%% present, will only return the permissions sets that equals to the queried permission. - If
%% the `resource_set` filter is present, will only return the permissions set of that resource
%% set.
-spec list_set_permissions(ctx:t(), binary(), binary()) -> openapi_utils:result().
list_set_permissions(Ctx, ProjId, EnvId) ->
    list_set_permissions(Ctx, ProjId, EnvId, #{}).

-spec list_set_permissions(ctx:t(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
list_set_permissions(Ctx, ProjId, EnvId, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"set_rules">>],
    openapi_utils:request(
        Ctx,
        get,
        Path,
        #{params => ['user_set', 'permission', 'resource_set', 'page', 'per_page']},
        Optional
    ).

%% @doc Unassign Set Permissions
%% Revokes permissions to a user set *on* a resource set.  If the permission is not granted, it
%% is skipped.
-spec unassign_set_permissions(
    ctx:t(),
    binary(),
    binary(),
    openapi_condition_set_rule_remove:openapi_condition_set_rule_remove()
) -> openapi_utils:result().
unassign_set_permissions(Ctx, ProjId, EnvId, OpenapiConditionSetRuleRemove) ->
    unassign_set_permissions(Ctx, ProjId, EnvId, OpenapiConditionSetRuleRemove, #{}).

-spec unassign_set_permissions(
    ctx:t(),
    binary(),
    binary(),
    openapi_condition_set_rule_remove:openapi_condition_set_rule_remove(),
    openapi_utils:options()
) -> openapi_utils:result().
unassign_set_permissions(Ctx, ProjId, EnvId, OpenapiConditionSetRuleRemove, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"set_rules">>],
    openapi_utils:request(
        Ctx, delete, Path, #{body => OpenapiConditionSetRuleRemove}, Optional
    ).
