-module(openapi_resource_instances_api).

-export([
    create_resource_instance/4, create_resource_instance/5,
    delete_resource_instance/4, delete_resource_instance/5,
    get_resource_instance/4, get_resource_instance/5,
    list_resource_instances/3, list_resource_instances/4,
    update_resource_instance/5, update_resource_instance/6
]).

%% @doc Create Resource Instance
%% Creates a new instance inside the Permit.io system.  If the instance is already created: will
%% return 200 instead of 201, and will return the existing instance object in the response body.
-spec create_resource_instance(
    ctx:t(),
    binary(),
    binary(),
    openapi_resource_instance_create:openapi_resource_instance_create()
) -> openapi_utils:result().
create_resource_instance(Ctx, ProjId, EnvId, OpenapiResourceInstanceCreate) ->
    create_resource_instance(Ctx, ProjId, EnvId, OpenapiResourceInstanceCreate, #{}).

-spec create_resource_instance(
    ctx:t(),
    binary(),
    binary(),
    openapi_resource_instance_create:openapi_resource_instance_create(),
    openapi_utils:options()
) -> openapi_utils:result().
create_resource_instance(Ctx, ProjId, EnvId, OpenapiResourceInstanceCreate, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"resource_instances">>],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiResourceInstanceCreate}, Optional).

%% @doc Delete Resource Instance
%% Deletes the instance and all its related data.
-spec delete_resource_instance(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
delete_resource_instance(Ctx, ProjId, EnvId, InstanceId) ->
    delete_resource_instance(Ctx, ProjId, EnvId, InstanceId, #{}).

-spec delete_resource_instance(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
delete_resource_instance(Ctx, ProjId, EnvId, InstanceId, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"resource_instances">>, InstanceId],
    openapi_utils:request(Ctx, delete, Path, #{}, Optional).

%% @doc Get Resource Instance
%% Gets a instance, if such instance exists. Otherwise returns 404.
-spec get_resource_instance(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
get_resource_instance(Ctx, ProjId, EnvId, InstanceId) ->
    get_resource_instance(Ctx, ProjId, EnvId, InstanceId, #{}).

-spec get_resource_instance(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
get_resource_instance(Ctx, ProjId, EnvId, InstanceId, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"resource_instances">>, InstanceId],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc List Resource Instances
%% Lists all the resource instances defined within an environment.
-spec list_resource_instances(ctx:t(), binary(), binary()) -> openapi_utils:result().
list_resource_instances(Ctx, ProjId, EnvId) ->
    list_resource_instances(Ctx, ProjId, EnvId, #{}).

-spec list_resource_instances(ctx:t(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
list_resource_instances(Ctx, ProjId, EnvId, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"resource_instances">>],
    openapi_utils:request(Ctx, get, Path, #{params => ['page', 'per_page']}, Optional).

%% @doc Update Resource Instance
%% Partially updates the instance definition. Fields that will be provided will be completely
%% overwritten.
-spec update_resource_instance(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_resource_instance_update:openapi_resource_instance_update()
) -> openapi_utils:result().
update_resource_instance(Ctx, ProjId, EnvId, InstanceId, OpenapiResourceInstanceUpdate) ->
    update_resource_instance(
        Ctx, ProjId, EnvId, InstanceId, OpenapiResourceInstanceUpdate, #{}
    ).

-spec update_resource_instance(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_resource_instance_update:openapi_resource_instance_update(),
    openapi_utils:options()
) -> openapi_utils:result().
update_resource_instance(
    Ctx, ProjId, EnvId, InstanceId, OpenapiResourceInstanceUpdate, Optional
) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"resource_instances">>, InstanceId],
    openapi_utils:request(Ctx, patch, Path, #{body => OpenapiResourceInstanceUpdate}, Optional).
