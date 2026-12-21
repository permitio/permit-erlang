-module(openapi_authentication_api).

-export([
    dev_login/2, dev_login/3,
    elements_login_as/2, elements_login_as/3,
    login/1, login/2,
    login_elements/2, login_elements/3,
    logout_get/1, logout_get/2,
    logout_post/1, logout_post/2,
    me/1, me/2,
    switch_organization/2, switch_organization/3
]).

%% @doc (DEV MODE) Login
%% The dev-login endpoints allows a developer inside permit.io to log in with an email address.
%% THIS IS ONLY AVAILABLE IN DEV MODE.
-spec dev_login(ctx:t(), openapi_dev_login:openapi_dev_login()) -> openapi_utils:result().
dev_login(Ctx, OpenapiDevLogin) ->
    dev_login(Ctx, OpenapiDevLogin, #{}).

-spec dev_login(ctx:t(), openapi_dev_login:openapi_dev_login(), openapi_utils:options()) ->
    openapi_utils:result().
dev_login(Ctx, OpenapiDevLogin, Optional) ->
    Path = [<<"v2">>, <<"auth">>, <<"devlogin">>],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiDevLogin}, Optional).

%% @doc Elements Login As

-spec elements_login_as(
    ctx:t(), openapi_user_login_request_input:openapi_user_login_request_input()
) -> openapi_utils:result().
elements_login_as(Ctx, OpenapiUserLoginRequestInput) ->
    elements_login_as(Ctx, OpenapiUserLoginRequestInput, #{}).

-spec elements_login_as(
    ctx:t(),
    openapi_user_login_request_input:openapi_user_login_request_input(),
    openapi_utils:options()
) -> openapi_utils:result().
elements_login_as(Ctx, OpenapiUserLoginRequestInput, Optional) ->
    Path = [<<"v2">>, <<"auth">>, <<"elements_login_as">>],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiUserLoginRequestInput}, Optional).

%% @doc Login
%% The login endpoint allows the frontend app to exchange a user JWT with a user session. The
%% user session is stored on an httpOnly + secure cookie.
-spec login(ctx:t()) -> openapi_utils:result().
login(Ctx) ->
    login(Ctx, #{}).

-spec login(ctx:t(), openapi_utils:options()) -> openapi_utils:result().
login(Ctx, Optional) ->
    Path = [<<"v2">>, <<"auth">>, <<"login">>],
    openapi_utils:request(Ctx, post, Path, #{params => ['invite_code']}, Optional).

%% @doc Login Elements
%% The login endpoint allows the frontend app to exchange a user JWT with a user session. The
%% user session is stored on an httpOnly + secure cookie.
-spec login_elements(ctx:t(), binary()) -> openapi_utils:result().
login_elements(Ctx, Token) ->
    login_elements(Ctx, Token, #{}).

-spec login_elements(ctx:t(), binary(), openapi_utils:options()) -> openapi_utils:result().
login_elements(Ctx, Token, Optional) ->
    Path = [<<"v2">>, <<"auth">>, <<"login_elements">>],
    openapi_utils:request(Ctx, get, Path, #{query => [{<<"token">>, Token}]}, Optional).

%% @doc Logout Get
%% The logout endpoint deletes the session cookie of a logged in user and invalidates cached
%% VCs.
-spec logout_get(ctx:t()) -> openapi_utils:result().
logout_get(Ctx) ->
    logout_get(Ctx, #{}).

-spec logout_get(ctx:t(), openapi_utils:options()) -> openapi_utils:result().
logout_get(Ctx, Optional) ->
    Path = [<<"v2">>, <<"auth">>, <<"logout">>],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc Logout Post
%% The logout endpoint deletes the session cookie of a logged in user and invalidates cached
%% VCs.
-spec logout_post(ctx:t()) -> openapi_utils:result().
logout_post(Ctx) ->
    logout_post(Ctx, #{}).

-spec logout_post(ctx:t(), openapi_utils:options()) -> openapi_utils:result().
logout_post(Ctx, Optional) ->
    Path = [<<"v2">>, <<"auth">>, <<"logout">>],
    openapi_utils:request(Ctx, post, Path, #{}, Optional).

%% @doc Me

-spec me(ctx:t()) -> openapi_utils:result().
me(Ctx) ->
    me(Ctx, #{}).

-spec me(ctx:t(), openapi_utils:options()) -> openapi_utils:result().
me(Ctx, Optional) ->
    Path = [<<"v2">>, <<"auth">>, <<"me">>],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc Switch Organization
%% Allows the user to switch his active organization (manipulates the user's login session).
%% This route will return a new login cookie to the user.
-spec switch_organization(ctx:t(), binary()) -> openapi_utils:result().
switch_organization(Ctx, OrgId) ->
    switch_organization(Ctx, OrgId, #{}).

-spec switch_organization(ctx:t(), binary(), openapi_utils:options()) -> openapi_utils:result().
switch_organization(Ctx, OrgId, Optional) ->
    Path = [<<"v2">>, <<"auth">>, <<"switch_org">>, OrgId],
    openapi_utils:request(Ctx, post, Path, #{}, Optional).
