-module(openapi_resources_api).

-export([
    create_resource/4, create_resource/5,
    delete_resource/4, delete_resource/5,
    get_resource/4, get_resource/5,
    list_resources/3, list_resources/4,
    replace_resource/5, replace_resource/6,
    update_resource/5, update_resource/6
]).

%% @doc Create Resource
%% Creates a new resource (a type of object you may protect with permissions).
-spec create_resource(
    ctx:t(), binary(), binary(), openapi_resource_create:openapi_resource_create()
) -> openapi_utils:result().
create_resource(Ctx, ProjId, EnvId, OpenapiResourceCreate) ->
    create_resource(Ctx, ProjId, EnvId, OpenapiResourceCreate, #{}).

-spec create_resource(
    ctx:t(),
    binary(),
    binary(),
    openapi_resource_create:openapi_resource_create(),
    openapi_utils:options()
) -> openapi_utils:result().
create_resource(Ctx, ProjId, EnvId, OpenapiResourceCreate, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"resources">>],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiResourceCreate}, Optional).

%% @doc Delete Resource
%% Deletes the resource and all its related data.
-spec delete_resource(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
delete_resource(Ctx, ProjId, EnvId, ResourceId) ->
    delete_resource(Ctx, ProjId, EnvId, ResourceId, #{}).

-spec delete_resource(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
delete_resource(Ctx, ProjId, EnvId, ResourceId, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"resources">>, ResourceId],
    openapi_utils:request(Ctx, delete, Path, #{}, Optional).

%% @doc Get Resource
%% Gets a single resource, if such resource exists.
-spec get_resource(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
get_resource(Ctx, ProjId, EnvId, ResourceId) ->
    get_resource(Ctx, ProjId, EnvId, ResourceId, #{}).

-spec get_resource(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
get_resource(Ctx, ProjId, EnvId, ResourceId, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"resources">>, ResourceId],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc List Resources
%% Lists all the resources defined in your schema.
-spec list_resources(ctx:t(), binary(), binary()) -> openapi_utils:result().
list_resources(Ctx, ProjId, EnvId) ->
    list_resources(Ctx, ProjId, EnvId, #{}).

-spec list_resources(ctx:t(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
list_resources(Ctx, ProjId, EnvId, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"resources">>],
    openapi_utils:request(
        Ctx, get, Path, #{params => ['include_built_in', 'page', 'per_page']}, Optional
    ).

%% @doc Replace Resource
%% Completely replaces the resource definition.  - If the resource key is changed, all role and
%% permissions assignments for the the resource will be revoked. - If the resource key is
%% unchanged, but some actions are removed or renamed from the resource definition, role and
%% permissions assignments for these actions will be revoked.  TODO: we need to decide if we are
%% auto-revoking, or if we are rejecting the PUT completely while there are permissions that can
%% be affected.
-spec replace_resource(
    ctx:t(), binary(), binary(), binary(), openapi_resource_replace:openapi_resource_replace()
) -> openapi_utils:result().
replace_resource(Ctx, ProjId, EnvId, ResourceId, OpenapiResourceReplace) ->
    replace_resource(Ctx, ProjId, EnvId, ResourceId, OpenapiResourceReplace, #{}).

-spec replace_resource(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_resource_replace:openapi_resource_replace(),
    openapi_utils:options()
) -> openapi_utils:result().
replace_resource(Ctx, ProjId, EnvId, ResourceId, OpenapiResourceReplace, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"resources">>, ResourceId],
    openapi_utils:request(Ctx, put, Path, #{body => OpenapiResourceReplace}, Optional).

%% @doc Update Resource
%% Partially updates the resource definition. Fields that will be provided will be completely
%% overwritten.
-spec update_resource(
    ctx:t(), binary(), binary(), binary(), openapi_resource_update:openapi_resource_update()
) -> openapi_utils:result().
update_resource(Ctx, ProjId, EnvId, ResourceId, OpenapiResourceUpdate) ->
    update_resource(Ctx, ProjId, EnvId, ResourceId, OpenapiResourceUpdate, #{}).

-spec update_resource(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_resource_update:openapi_resource_update(),
    openapi_utils:options()
) -> openapi_utils:result().
update_resource(Ctx, ProjId, EnvId, ResourceId, OpenapiResourceUpdate, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"resources">>, ResourceId],
    openapi_utils:request(Ctx, patch, Path, #{body => OpenapiResourceUpdate}, Optional).
