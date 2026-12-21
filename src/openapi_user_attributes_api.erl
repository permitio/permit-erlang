-module(openapi_user_attributes_api).

-export([
    create_user_attribute/4, create_user_attribute/5,
    delete_user_attribute/4, delete_user_attribute/5,
    get_user_attribute/4, get_user_attribute/5,
    list_user_attributes/3, list_user_attributes/4,
    update_user_attribute/5, update_user_attribute/6
]).

%% @doc Create User Attribute
%% Creates a new attribute for the User resource.
-spec create_user_attribute(
    ctx:t(),
    binary(),
    binary(),
    openapi_resource_attribute_create:openapi_resource_attribute_create()
) -> openapi_utils:result().
create_user_attribute(Ctx, ProjId, EnvId, OpenapiResourceAttributeCreate) ->
    create_user_attribute(Ctx, ProjId, EnvId, OpenapiResourceAttributeCreate, #{}).

-spec create_user_attribute(
    ctx:t(),
    binary(),
    binary(),
    openapi_resource_attribute_create:openapi_resource_attribute_create(),
    openapi_utils:options()
) -> openapi_utils:result().
create_user_attribute(Ctx, ProjId, EnvId, OpenapiResourceAttributeCreate, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"users">>, <<"attributes">>],
    openapi_utils:request(
        Ctx,
        post,
        Path,
        #{params => ['resource_id'], body => OpenapiResourceAttributeCreate},
        Optional
    ).

%% @doc Delete User Attribute
%% Deletes the attribute and all its related data.  Note: If the attribute is used by policies,
%% removing it will cause the attribute to evaluate as `undefined`.
-spec delete_user_attribute(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
delete_user_attribute(Ctx, ProjId, EnvId, AttributeId) ->
    delete_user_attribute(Ctx, ProjId, EnvId, AttributeId, #{}).

-spec delete_user_attribute(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
delete_user_attribute(Ctx, ProjId, EnvId, AttributeId, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"users">>, <<"attributes">>, AttributeId],
    openapi_utils:request(
        Ctx, delete, Path, #{params => ['resource_id', 'page', 'per_page']}, Optional
    ).

%% @doc Get User Attribute
%% Gets a single attribute defined on the User resource, if such attribute exists.
-spec get_user_attribute(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
get_user_attribute(Ctx, ProjId, EnvId, AttributeId) ->
    get_user_attribute(Ctx, ProjId, EnvId, AttributeId, #{}).

-spec get_user_attribute(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
get_user_attribute(Ctx, ProjId, EnvId, AttributeId, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"users">>, <<"attributes">>, AttributeId],
    openapi_utils:request(Ctx, get, Path, #{params => ['resource_id']}, Optional).

%% @doc List User Attributes
%% Lists all the attributes defined on the User resource.
-spec list_user_attributes(ctx:t(), binary(), binary()) -> openapi_utils:result().
list_user_attributes(Ctx, ProjId, EnvId) ->
    list_user_attributes(Ctx, ProjId, EnvId, #{}).

-spec list_user_attributes(ctx:t(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
list_user_attributes(Ctx, ProjId, EnvId, Optional) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"users">>, <<"attributes">>],
    openapi_utils:request(
        Ctx, get, Path, #{params => ['resource_id', 'page', 'per_page']}, Optional
    ).

%% @doc Update User Attribute
%% Partially updates the attribute defined on the User resource. Fields that will be provided
%% will be completely overwritten.
-spec update_user_attribute(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_resource_attribute_update:openapi_resource_attribute_update()
) -> openapi_utils:result().
update_user_attribute(Ctx, ProjId, EnvId, AttributeId, OpenapiResourceAttributeUpdate) ->
    update_user_attribute(Ctx, ProjId, EnvId, AttributeId, OpenapiResourceAttributeUpdate, #{}).

-spec update_user_attribute(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_resource_attribute_update:openapi_resource_attribute_update(),
    openapi_utils:options()
) -> openapi_utils:result().
update_user_attribute(
    Ctx, ProjId, EnvId, AttributeId, OpenapiResourceAttributeUpdate, Optional
) ->
    Path = [<<"v2">>, <<"schema">>, ProjId, EnvId, <<"users">>, <<"attributes">>, AttributeId],
    openapi_utils:request(
        Ctx,
        patch,
        Path,
        #{params => ['resource_id'], body => OpenapiResourceAttributeUpdate},
        Optional
    ).
