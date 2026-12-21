-module(openapi_members_api).

-export([
    delete_organization_member/2, delete_organization_member/3,
    get_authenticated_member/1, get_authenticated_member/2,
    get_organization_member/2, get_organization_member/3,
    list_organization_members/1, list_organization_members/2,
    update_organization_member/3, update_organization_member/4
]).

%% @doc Delete Organization Member
%% Deletes an account member matching the given id or email address. The member will be removed
%% from the active account in permit.io.  If the member is the only member in its account
%% (organization), returns 400 (bad request), due to nobody remains with access to the account,
%% meaning deletion of the entire account (org). To completely remove an account, call DELETE
%% `/orgs/{org}`.
-spec delete_organization_member(ctx:t(), binary()) -> openapi_utils:result().
delete_organization_member(Ctx, MemberId) ->
    delete_organization_member(Ctx, MemberId, #{}).

-spec delete_organization_member(ctx:t(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
delete_organization_member(Ctx, MemberId, Optional) ->
    Path = [<<"v2">>, <<"members">>, MemberId],
    openapi_utils:request(Ctx, delete, Path, #{}, Optional).

%% @doc Get the authenticated account member
%% Gets the authenticated account member's details.
-spec get_authenticated_member(ctx:t()) -> openapi_utils:result().
get_authenticated_member(Ctx) ->
    get_authenticated_member(Ctx, #{}).

-spec get_authenticated_member(ctx:t(), openapi_utils:options()) -> openapi_utils:result().
get_authenticated_member(Ctx, Optional) ->
    Path = [<<"v2">>, <<"members">>, <<"me">>],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc Get Organization Member
%% Gets a single account member by its id or email address. matching the given member, if no
%% such member exists under the current active account (organization), returns 404.
-spec get_organization_member(ctx:t(), binary()) -> openapi_utils:result().
get_organization_member(Ctx, MemberId) ->
    get_organization_member(Ctx, MemberId, #{}).

-spec get_organization_member(ctx:t(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
get_organization_member(Ctx, MemberId, Optional) ->
    Path = [<<"v2">>, <<"members">>, MemberId],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc List Organization Members
%% Lists all the account members that have access to the current active account. The active
%% account/organization is determined by the API Key used or by the authenticated session id.
-spec list_organization_members(ctx:t()) -> openapi_utils:result().
list_organization_members(Ctx) ->
    list_organization_members(Ctx, #{}).

-spec list_organization_members(ctx:t(), openapi_utils:options()) -> openapi_utils:result().
list_organization_members(Ctx, Optional) ->
    Path = [<<"v2">>, <<"members">>],
    openapi_utils:request(Ctx, get, Path, #{params => ['page', 'per_page']}, Optional).

%% @doc Update Organization Member
%% Updates an account member's settings.
-spec update_organization_member(
    ctx:t(), binary(), openapi_org_member_update:openapi_org_member_update()
) -> openapi_utils:result().
update_organization_member(Ctx, MemberId, OpenapiOrgMemberUpdate) ->
    update_organization_member(Ctx, MemberId, OpenapiOrgMemberUpdate, #{}).

-spec update_organization_member(
    ctx:t(),
    binary(),
    openapi_org_member_update:openapi_org_member_update(),
    openapi_utils:options()
) -> openapi_utils:result().
update_organization_member(Ctx, MemberId, OpenapiOrgMemberUpdate, Optional) ->
    Path = [<<"v2">>, <<"members">>, MemberId],
    openapi_utils:request(Ctx, patch, Path, #{body => OpenapiOrgMemberUpdate}, Optional).
