-module(openapi_policy_git_repositories_api).

-export([
    activate_policy_repo/3, activate_policy_repo/4,
    create_policy_repo/3, create_policy_repo/4,
    delete_policy_repo/3, delete_policy_repo/4,
    disable_active_policy_repo/2, disable_active_policy_repo/3,
    get_active_policy_repo/2, get_active_policy_repo/3,
    get_policy_repo/3, get_policy_repo/4,
    list_policy_repos/2, list_policy_repos/3
]).

%% @doc Activate Policy Repo
%% Disable the currently active policy repo, this action means to turn off the gitops feature.
%% If there is no active policy repo, this action will do nothing.
-spec activate_policy_repo(ctx:t(), binary(), binary()) -> openapi_utils:result().
activate_policy_repo(Ctx, ProjId, RepoId) ->
    activate_policy_repo(Ctx, ProjId, RepoId, #{}).

-spec activate_policy_repo(ctx:t(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
activate_policy_repo(Ctx, ProjId, RepoId, Optional) ->
    Path = [<<"v2">>, <<"projects">>, ProjId, <<"repos">>, RepoId, <<"activate">>],
    openapi_utils:request(Ctx, put, Path, #{}, Optional).

%% @doc Create Policy Repo
%% Creates a new policy repository configuration under a given project. The given repository is
%% created with status 'pending', it will be changed and used as the 'active' repository for the
%% policy only after a successful attempt to use it. The repository main branch must be present
%% in the remote.
-spec create_policy_repo(
    ctx:t(), binary(), openapi_policy_repo_create:openapi_policy_repo_create()
) -> openapi_utils:result().
create_policy_repo(Ctx, ProjId, OpenapiPolicyRepoCreate) ->
    create_policy_repo(Ctx, ProjId, OpenapiPolicyRepoCreate, #{}).

-spec create_policy_repo(
    ctx:t(),
    binary(),
    openapi_policy_repo_create:openapi_policy_repo_create(),
    openapi_utils:options()
) -> openapi_utils:result().
create_policy_repo(Ctx, ProjId, OpenapiPolicyRepoCreate, Optional) ->
    Path = [<<"v2">>, <<"projects">>, ProjId, <<"repos">>],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiPolicyRepoCreate}, Optional).

%% @doc Delete Policy Repo
%% Deletes an environment and all its related data.
-spec delete_policy_repo(ctx:t(), binary(), binary()) -> openapi_utils:result().
delete_policy_repo(Ctx, ProjId, RepoId) ->
    delete_policy_repo(Ctx, ProjId, RepoId, #{}).

-spec delete_policy_repo(ctx:t(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
delete_policy_repo(Ctx, ProjId, RepoId, Optional) ->
    Path = [<<"v2">>, <<"projects">>, ProjId, <<"repos">>, RepoId],
    openapi_utils:request(Ctx, delete, Path, #{}, Optional).

%% @doc Disable Active Policy Repo
%% Disable the currently active policy repo, this action means to turn off the gitops feature.
%% If there is no active policy repo, this action will do nothing.
-spec disable_active_policy_repo(ctx:t(), binary()) -> openapi_utils:result().
disable_active_policy_repo(Ctx, ProjId) ->
    disable_active_policy_repo(Ctx, ProjId, #{}).

-spec disable_active_policy_repo(ctx:t(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
disable_active_policy_repo(Ctx, ProjId, Optional) ->
    Path = [<<"v2">>, <<"projects">>, ProjId, <<"repos">>, <<"disable">>],
    openapi_utils:request(Ctx, put, Path, #{}, Optional).

%% @doc Get Active Policy Repo
%% Gets the currently active repository, if such repository exists.
-spec get_active_policy_repo(ctx:t(), binary()) -> openapi_utils:result().
get_active_policy_repo(Ctx, ProjId) ->
    get_active_policy_repo(Ctx, ProjId, #{}).

-spec get_active_policy_repo(ctx:t(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
get_active_policy_repo(Ctx, ProjId, Optional) ->
    Path = [<<"v2">>, <<"projects">>, ProjId, <<"repos">>, <<"active">>],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc Get Policy Repo
%% Gets a single repository matching the given repo_id, if such repository exists.
-spec get_policy_repo(ctx:t(), binary(), binary()) -> openapi_utils:result().
get_policy_repo(Ctx, ProjId, RepoId) ->
    get_policy_repo(Ctx, ProjId, RepoId, #{}).

-spec get_policy_repo(ctx:t(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
get_policy_repo(Ctx, ProjId, RepoId, Optional) ->
    Path = [<<"v2">>, <<"projects">>, ProjId, <<"repos">>, RepoId],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc List Policy Repos
%% Lists all the policy repositories under a given project.
-spec list_policy_repos(ctx:t(), binary()) -> openapi_utils:result().
list_policy_repos(Ctx, ProjId) ->
    list_policy_repos(Ctx, ProjId, #{}).

-spec list_policy_repos(ctx:t(), binary(), openapi_utils:options()) -> openapi_utils:result().
list_policy_repos(Ctx, ProjId, Optional) ->
    Path = [<<"v2">>, <<"projects">>, ProjId, <<"repos">>],
    openapi_utils:request(Ctx, get, Path, #{params => ['page', 'per_page']}, Optional).
