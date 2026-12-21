-module(openapi_resource_attributes_api).

-export([
    create_resource_attribute/5, create_resource_attribute/6,
    delete_resource_attribute/5, delete_resource_attribute/6,
    get_resource_attribute/5, get_resource_attribute/6,
    list_resource_attributes/4, list_resource_attributes/5,
    update_resource_attribute/6, update_resource_attribute/7
]).

%% @doc Create Resource Attribute
%% Creates a new attribute as part of the resource definition.
-spec create_resource_attribute(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_resource_attribute_create:openapi_resource_attribute_create()
) -> openapi_utils:result().
create_resource_attribute(Ctx, ProjId, EnvId, ResourceId, OpenapiResourceAttributeCreate) ->
    create_resource_attribute(
        Ctx, ProjId, EnvId, ResourceId, OpenapiResourceAttributeCreate, #{}
    ).

-spec create_resource_attribute(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    openapi_resource_attribute_create:openapi_resource_attribute_create(),
    openapi_utils:options()
) -> openapi_utils:result().
create_resource_attribute(
    Ctx, ProjId, EnvId, ResourceId, OpenapiResourceAttributeCreate, Optional
) ->
    Path = [
        <<"v2">>, <<"schema">>, ProjId, EnvId, <<"resources">>, ResourceId, <<"attributes">>
    ],
    openapi_utils:request(Ctx, post, Path, #{body => OpenapiResourceAttributeCreate}, Optional).

%% @doc Delete Resource Attribute
%% Deletes the attribute and all its related data.  Note: If the attribute is used by policies,
%% removing it will cause the attribute to evaluate as `undefined`.
-spec delete_resource_attribute(ctx:t(), binary(), binary(), binary(), binary()) ->
    openapi_utils:result().
delete_resource_attribute(Ctx, ProjId, EnvId, ResourceId, AttributeId) ->
    delete_resource_attribute(Ctx, ProjId, EnvId, ResourceId, AttributeId, #{}).

-spec delete_resource_attribute(
    ctx:t(), binary(), binary(), binary(), binary(), openapi_utils:options()
) -> openapi_utils:result().
delete_resource_attribute(Ctx, ProjId, EnvId, ResourceId, AttributeId, Optional) ->
    Path = [
        <<"v2">>,
        <<"schema">>,
        ProjId,
        EnvId,
        <<"resources">>,
        ResourceId,
        <<"attributes">>,
        AttributeId
    ],
    openapi_utils:request(Ctx, delete, Path, #{params => ['page', 'per_page']}, Optional).

%% @doc Get Resource Attribute
%% Gets a single attribute defined on the resource, if such attribute exists.
-spec get_resource_attribute(ctx:t(), binary(), binary(), binary(), binary()) ->
    openapi_utils:result().
get_resource_attribute(Ctx, ProjId, EnvId, ResourceId, AttributeId) ->
    get_resource_attribute(Ctx, ProjId, EnvId, ResourceId, AttributeId, #{}).

-spec get_resource_attribute(
    ctx:t(), binary(), binary(), binary(), binary(), openapi_utils:options()
) -> openapi_utils:result().
get_resource_attribute(Ctx, ProjId, EnvId, ResourceId, AttributeId, Optional) ->
    Path = [
        <<"v2">>,
        <<"schema">>,
        ProjId,
        EnvId,
        <<"resources">>,
        ResourceId,
        <<"attributes">>,
        AttributeId
    ],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc List Resource Attributes
%% Lists all the attributes defined on the resource.
-spec list_resource_attributes(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
list_resource_attributes(Ctx, ProjId, EnvId, ResourceId) ->
    list_resource_attributes(Ctx, ProjId, EnvId, ResourceId, #{}).

-spec list_resource_attributes(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
list_resource_attributes(Ctx, ProjId, EnvId, ResourceId, Optional) ->
    Path = [
        <<"v2">>, <<"schema">>, ProjId, EnvId, <<"resources">>, ResourceId, <<"attributes">>
    ],
    openapi_utils:request(Ctx, get, Path, #{params => ['page', 'per_page']}, Optional).

%% @doc Update Resource Attribute
%% Partially updates the attribute defined on a resource. Fields that will be provided will be
%% completely overwritten.
-spec update_resource_attribute(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    binary(),
    openapi_resource_attribute_update:openapi_resource_attribute_update()
) -> openapi_utils:result().
update_resource_attribute(
    Ctx, ProjId, EnvId, ResourceId, AttributeId, OpenapiResourceAttributeUpdate
) ->
    update_resource_attribute(
        Ctx, ProjId, EnvId, ResourceId, AttributeId, OpenapiResourceAttributeUpdate, #{}
    ).

-spec update_resource_attribute(
    ctx:t(),
    binary(),
    binary(),
    binary(),
    binary(),
    openapi_resource_attribute_update:openapi_resource_attribute_update(),
    openapi_utils:options()
) -> openapi_utils:result().
update_resource_attribute(
    Ctx, ProjId, EnvId, ResourceId, AttributeId, OpenapiResourceAttributeUpdate, Optional
) ->
    Path = [
        <<"v2">>,
        <<"schema">>,
        ProjId,
        EnvId,
        <<"resources">>,
        ResourceId,
        <<"attributes">>,
        AttributeId
    ],
    openapi_utils:request(
        Ctx, patch, Path, #{body => OpenapiResourceAttributeUpdate}, Optional
    ).
