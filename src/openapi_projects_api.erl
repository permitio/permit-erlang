-module(openapi_projects_api).

-export([
    create_project/2, create_project/3,
    delete_project/2, delete_project/3,
    get_project/2, get_project/3,
    list_projects/1, list_projects/2,
    update_project/3, update_project/4
]).

%% @doc Create Project
%% Creates a new project under the active organization.
-spec create_project(ctx:t(), openapi_project_create:openapi_project_create()) ->
    openapi_utils:result().
create_project(Ctx, OpenapiProjectCreate) ->
    create_project(Ctx, OpenapiProjectCreate, #{}).

-spec create_project(
    ctx:t(), openapi_project_create:openapi_project_create(), openapi_utils:options()
) -> openapi_utils:result().
create_project(Ctx, OpenapiProjectCreate, Optional) ->
    Path = [<<"v2">>, <<"projects">>],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiProjectCreate}, Optional).

%% @doc Delete Project
%% Deletes the project and all its related data.
-spec delete_project(ctx:t(), binary()) -> openapi_utils:result().
delete_project(Ctx, ProjId) ->
    delete_project(Ctx, ProjId, #{}).

-spec delete_project(ctx:t(), binary(), openapi_utils:options()) -> openapi_utils:result().
delete_project(Ctx, ProjId, Optional) ->
    Path = [<<"v2">>, <<"projects">>, ProjId],
    openapi_utils:request(Ctx, delete, Path, #{}, Optional).

%% @doc Get Project
%% Gets a single project matching the given proj_id, if such project exists.
-spec get_project(ctx:t(), binary()) -> openapi_utils:result().
get_project(Ctx, ProjId) ->
    get_project(Ctx, ProjId, #{}).

-spec get_project(ctx:t(), binary(), openapi_utils:options()) -> openapi_utils:result().
get_project(Ctx, ProjId, Optional) ->
    Path = [<<"v2">>, <<"projects">>, ProjId],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc List Projects
%% Lists all the projects under the active organization.
-spec list_projects(ctx:t()) -> openapi_utils:result().
list_projects(Ctx) ->
    list_projects(Ctx, #{}).

-spec list_projects(ctx:t(), openapi_utils:options()) -> openapi_utils:result().
list_projects(Ctx, Optional) ->
    Path = [<<"v2">>, <<"projects">>],
    openapi_utils:request(Ctx, get, Path, #{params => ['page', 'per_page']}, Optional).

%% @doc Update Project
%% Updates the project.
-spec update_project(ctx:t(), binary(), openapi_project_update:openapi_project_update()) ->
    openapi_utils:result().
update_project(Ctx, ProjId, OpenapiProjectUpdate) ->
    update_project(Ctx, ProjId, OpenapiProjectUpdate, #{}).

-spec update_project(
    ctx:t(), binary(), openapi_project_update:openapi_project_update(), openapi_utils:options()
) -> openapi_utils:result().
update_project(Ctx, ProjId, OpenapiProjectUpdate, Optional) ->
    Path = [<<"v2">>, <<"projects">>, ProjId],
    openapi_utils:request(Ctx, patch, Path, #{body => OpenapiProjectUpdate}, Optional).
