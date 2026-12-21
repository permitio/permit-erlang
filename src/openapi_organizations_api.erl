-module(openapi_organizations_api).

-export([
    cancel_invite/3, cancel_invite/4,
    create_organization/2, create_organization/3,
    delete_organization/2, delete_organization/3,
    get_active_organization/1, get_active_organization/2,
    get_organization/2, get_organization/3,
    invite_members_to_organization/3, invite_members_to_organization/4,
    list_organization_invites/2, list_organization_invites/3,
    list_organizations/1, list_organizations/2,
    update_organization/3, update_organization/4
]).

%% @doc Cancel Invite
%% Cancels an invite that was sent to a new member.
-spec cancel_invite(ctx:t(), binary(), binary()) -> openapi_utils:result().
cancel_invite(Ctx, OrgId, InviteId) ->
    cancel_invite(Ctx, OrgId, InviteId, #{}).

-spec cancel_invite(ctx:t(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
cancel_invite(Ctx, OrgId, InviteId, Optional) ->
    Path = [<<"v2">>, <<"orgs">>, OrgId, <<"invites">>, InviteId],
    openapi_utils:request(Ctx, delete, Path, #{}, Optional).

%% @doc Create Organization
%% Creates a new organization that will be owned by the authenticated actor (i.e: human team
%% member or api key).
-spec create_organization(ctx:t(), openapi_organization_create:openapi_organization_create()) ->
    openapi_utils:result().
create_organization(Ctx, OpenapiOrganizationCreate) ->
    create_organization(Ctx, OpenapiOrganizationCreate, #{}).

-spec create_organization(
    ctx:t(), openapi_organization_create:openapi_organization_create(), openapi_utils:options()
) -> openapi_utils:result().
create_organization(Ctx, OpenapiOrganizationCreate, Optional) ->
    Path = [<<"v2">>, <<"orgs">>],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiOrganizationCreate}, Optional).

%% @doc Delete Organization
%% Deletes an organization (Permit.io account) and all its related data.
-spec delete_organization(ctx:t(), binary()) -> openapi_utils:result().
delete_organization(Ctx, OrgId) ->
    delete_organization(Ctx, OrgId, #{}).

-spec delete_organization(ctx:t(), binary(), openapi_utils:options()) -> openapi_utils:result().
delete_organization(Ctx, OrgId, Optional) ->
    Path = [<<"v2">>, <<"orgs">>, OrgId],
    openapi_utils:request(Ctx, delete, Path, #{}, Optional).

%% @doc Get Active Organization
%% Gets a single organization (Permit.io account) matching the given org_id, if such org exists
%% and can be accessed by the authenticated actor.
-spec get_active_organization(ctx:t()) -> openapi_utils:result().
get_active_organization(Ctx) ->
    get_active_organization(Ctx, #{}).

-spec get_active_organization(ctx:t(), openapi_utils:options()) -> openapi_utils:result().
get_active_organization(Ctx, Optional) ->
    Path = [<<"v2">>, <<"orgs">>, <<"active">>, <<"org">>],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc Get Organization
%% Gets a single organization (Permit.io account) matching the given org_id, if such org exists
%% and can be accessed by the authenticated actor.
-spec get_organization(ctx:t(), binary()) -> openapi_utils:result().
get_organization(Ctx, OrgId) ->
    get_organization(Ctx, OrgId, #{}).

-spec get_organization(ctx:t(), binary(), openapi_utils:options()) -> openapi_utils:result().
get_organization(Ctx, OrgId, Optional) ->
    Path = [<<"v2">>, <<"orgs">>, OrgId],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc Invite Members To Organization
%% Invite new members into the organization.
-spec invite_members_to_organization(ctx:t(), binary(), list()) -> openapi_utils:result().
invite_members_to_organization(Ctx, OrgId, OpenapiInviteCreateArray) ->
    invite_members_to_organization(Ctx, OrgId, OpenapiInviteCreateArray, #{}).

-spec invite_members_to_organization(ctx:t(), binary(), list(), openapi_utils:options()) ->
    openapi_utils:result().
invite_members_to_organization(Ctx, OrgId, OpenapiInviteCreateArray, Optional) ->
    Path = [<<"v2">>, <<"orgs">>, OrgId, <<"invites">>],
    openapi_utils:request(
        Ctx,
        post,
        Path,
        #{params => ['inviter_name', 'inviter_email'], body => OpenapiInviteCreateArray},
        Optional
    ).

%% @doc List Organization Invites
%% Lists pending organization invites
-spec list_organization_invites(ctx:t(), binary()) -> openapi_utils:result().
list_organization_invites(Ctx, OrgId) ->
    list_organization_invites(Ctx, OrgId, #{}).

-spec list_organization_invites(ctx:t(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
list_organization_invites(Ctx, OrgId, Optional) ->
    Path = [<<"v2">>, <<"orgs">>, OrgId, <<"invites">>],
    openapi_utils:request(Ctx, get, Path, #{params => ['page', 'per_page']}, Optional).

%% @doc List Organizations
%% Lists all the organizations that can be accessed by the authenticated actor (i.e: human team
%% member or api key).
-spec list_organizations(ctx:t()) -> openapi_utils:result().
list_organizations(Ctx) ->
    list_organizations(Ctx, #{}).

-spec list_organizations(ctx:t(), openapi_utils:options()) -> openapi_utils:result().
list_organizations(Ctx, Optional) ->
    Path = [<<"v2">>, <<"orgs">>],
    openapi_utils:request(Ctx, get, Path, #{params => ['page', 'per_page']}, Optional).

%% @doc Update Organization
%% Updates the organization's profile.
-spec update_organization(
    ctx:t(), binary(), openapi_organization_update:openapi_organization_update()
) -> openapi_utils:result().
update_organization(Ctx, OrgId, OpenapiOrganizationUpdate) ->
    update_organization(Ctx, OrgId, OpenapiOrganizationUpdate, #{}).

-spec update_organization(
    ctx:t(),
    binary(),
    openapi_organization_update:openapi_organization_update(),
    openapi_utils:options()
) -> openapi_utils:result().
update_organization(Ctx, OrgId, OpenapiOrganizationUpdate, Optional) ->
    Path = [<<"v2">>, <<"orgs">>, OrgId],
    openapi_utils:request(Ctx, patch, Path, #{body => OpenapiOrganizationUpdate}, Optional).
