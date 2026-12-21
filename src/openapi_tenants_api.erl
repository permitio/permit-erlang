-module(openapi_tenants_api).

-export([
    create_tenant/4, create_tenant/5,
    delete_tenant/4, delete_tenant/5,
    delete_tenant_user/5, delete_tenant_user/6,
    get_tenant/4, get_tenant/5,
    list_tenant_users/4, list_tenant_users/5,
    list_tenants/3, list_tenants/4,
    update_tenant/5, update_tenant/6
]).

%% @doc Create Tenant
%% Creates a new tenant inside the Permit.io system.  If the tenant is already created: will
%% return 200 instead of 201, and will return the existing tenant object in the response body.
-spec create_tenant(ctx:t(), binary(), binary(), openapi_tenant_create:openapi_tenant_create()) ->
    openapi_utils:result().
create_tenant(Ctx, ProjId, EnvId, OpenapiTenantCreate) ->
    create_tenant(Ctx, ProjId, EnvId, OpenapiTenantCreate, #{}).

-spec create_tenant(
    ctx:t(),
    binary(),
    binary(),
    openapi_tenant_create:openapi_tenant_create(),
    openapi_utils:options()
) -> openapi_utils:result().
create_tenant(Ctx, ProjId, EnvId, OpenapiTenantCreate, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"tenants">>],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiTenantCreate}, Optional).

%% @doc Delete Tenant
%% Deletes the tenant and all its related data.
-spec delete_tenant(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
delete_tenant(Ctx, ProjId, EnvId, TenantId) ->
    delete_tenant(Ctx, ProjId, EnvId, TenantId, #{}).

-spec delete_tenant(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
delete_tenant(Ctx, ProjId, EnvId, TenantId, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"tenants">>, TenantId],
    openapi_utils:request(Ctx, delete, Path, #{}, Optional).

%% @doc Delete Tenant User
%% Deletes a user under a tenant.
-spec delete_tenant_user(ctx:t(), binary(), binary(), binary(), binary()) ->
    openapi_utils:result().
delete_tenant_user(Ctx, ProjId, EnvId, TenantId, UserId) ->
    delete_tenant_user(Ctx, ProjId, EnvId, TenantId, UserId, #{}).

-spec delete_tenant_user(
    ctx:t(), binary(), binary(), binary(), binary(), openapi_utils:options()
) ->
    openapi_utils:result().
delete_tenant_user(Ctx, ProjId, EnvId, TenantId, UserId, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"tenants">>, TenantId, <<"users">>, UserId],
    openapi_utils:request(Ctx, delete, Path, #{}, Optional).

%% @doc Get Tenant
%% Gets a tenant, if such tenant exists. Otherwise returns 404.
-spec get_tenant(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
get_tenant(Ctx, ProjId, EnvId, TenantId) ->
    get_tenant(Ctx, ProjId, EnvId, TenantId, #{}).

-spec get_tenant(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
get_tenant(Ctx, ProjId, EnvId, TenantId, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"tenants">>, TenantId],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc List Tenant Users

-spec list_tenant_users(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
list_tenant_users(Ctx, ProjId, TenantId, EnvId) ->
    list_tenant_users(Ctx, ProjId, TenantId, EnvId, #{}).

-spec list_tenant_users(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
list_tenant_users(Ctx, ProjId, TenantId, EnvId, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"tenants">>, TenantId, <<"users">>],
    openapi_utils:request(
        Ctx, get, Path, #{params => ['search', 'page', 'per_page']}, Optional
    ).

%% @doc List Tenants
%% Lists all the tenants defined within an environment.
-spec list_tenants(ctx:t(), binary(), binary()) -> openapi_utils:result().
list_tenants(Ctx, ProjId, EnvId) ->
    list_tenants(Ctx, ProjId, EnvId, #{}).

-spec list_tenants(ctx:t(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
list_tenants(Ctx, ProjId, EnvId, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"tenants">>],
    openapi_utils:request(
        Ctx, get, Path, #{params => ['search', 'page', 'per_page']}, Optional
    ).

%% @doc Update Tenant
%% Partially updates the tenant definition. Fields that will be provided will be completely
%% overwritten.
-spec update_tenant(
    ctx:t(), binary(), binary(), binary(), openapi_tenant_update:openapi_tenant_update()
) -> openapi_utils:result().
update_tenant(Ctx, ProjId, EnvId, TenantId, OpenapiTenantUpdate) ->
    update_tenant(Ctx, ProjId, EnvId, TenantId, OpenapiTenantUpdate, #{}).

-spec update_tenant(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_tenant_update:openapi_tenant_update(),
    openapi_utils:options()
) -> openapi_utils:result().
update_tenant(Ctx, ProjId, EnvId, TenantId, OpenapiTenantUpdate, Optional) ->
    Path = [<<"v2">>, <<"facts">>, ProjId, EnvId, <<"tenants">>, TenantId],
    openapi_utils:request(Ctx, patch, Path, #{body => OpenapiTenantUpdate}, Optional).
