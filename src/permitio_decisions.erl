-module(permitio_decisions).
-moduledoc false.
%% The bodies of the permission checks, and what in a reply is a decision. docs/decisions.md says
%% what each reply means.

-export([check/4, checks/2, asker/3, filter/3, url_check/3]).
-export([tenants_query/3, permissions_query/3, authorized_query/4, tenant_header/1]).
-export([asked/2, list/2, indexed/3, fields/4, free/3, resource/4, resource_type/2]).
-export([hidden_keys/1]).
-export([own/1, context/4]).
-export([decision/3, decisions/2, counted/3, allowed_tenants/1, user_tenants/1, permissions/1]).
-export([authorized_users/1, local_role_assignment/1]).
-export_type([asker/0, form/0]).

-type json() :: permitio_json:json().
-type json_map() :: #{binary() => json()}.
%% The user, the action and the context that all checks of a filter have.
-type asker() :: {json_map(), Context :: json_map()}.

%% `one_tenant` needs a tenant, and sends it twice, as the PDP reads it. `all_tenants` needs none.
-type form() :: one_tenant | all_tenants.

%%% Requests

%% The path is empty for a call with one check, or the place of the check in a list.
-spec check(permitio_config:settings(), term(), Path :: iodata(), form()) -> json_map().
check(Settings, Check, Path, Form) ->
    ok = fields([user, action, resource], [context], Check, Path),
    #{user := User, action := Action, resource := Resource} = Check,
    At = fun(Name) -> permitio_codec:at(Path, Name) end,
    context(Settings, maps:get(context, Check, #{}), At(context), #{
        ~"user" => user(User, At(user)),
        ~"action" => asked(Action, At(action)),
        ~"resource" => resource(Settings, Resource, At(resource), Form)
    }).

-spec checks(permitio_config:settings(), term()) -> [json_map()].
checks(Settings, Checks) ->
    ok = list(Checks, ~"the checks"),
    indexed(fun(Check, Path) -> check(Settings, Check, Path, one_tenant) end, Checks, ~"checks").

-spec asker(User :: term(), Action :: term(), Options :: term()) -> asker().
asker(User, Action, Options) ->
    Context = map(own([resource], Options), ~"context"),
    case Options of
        #{resource := ResourceOf} when not is_function(ResourceOf, 1) ->
            permitio_codec:refuse(~"the option resource", ~"must be a function of one object");
        #{} ->
            ok
    end,
    {#{~"user" => user(User, ~"user"), ~"action" => asked(Action, ~"action")}, Context}.

-spec filter(permitio_config:settings(), asker(), Resources :: [term()]) -> [json_map()].
filter(Settings, {Who, Context}, Resources) ->
    Body = context(Settings, Context, ~"context", Who),
    Check = fun(Resource, Path) ->
        Body#{~"resource" => resource(Settings, Resource, Path, one_tenant)}
    end,
    indexed(Check, Resources, ~"objects").

-spec url_check(permitio_config:settings(), Asked, Options :: term()) -> json_map() when
    Asked :: {User :: term(), Request :: term(), Tenant :: term()}.
url_check(Settings, {User, Request, Tenant}, Options) ->
    ok = fields([method, url], [], Request, ~"the request"),
    #{method := Method, url := Url} = Request,
    context(Settings, own(Options), ~"context", #{
        ~"user" => user(User, ~"user"),
        ~"http_method" => asked(Method, ~"method"),
        ~"url" => asked(Url, ~"url"),
        ~"tenant" => asked(Tenant, ~"tenant")
    }).

-spec tenants_query(permitio_config:settings(), User :: term(), Options :: term()) -> json_map().
tenants_query(Settings, User, Options) ->
    context(Settings, own(Options), ~"context", #{~"user" => user(User, ~"user")}).

-spec permissions_query(permitio_config:settings(), User :: term(), Options :: term()) ->
    json_map().
permissions_query(Settings, User, Options) ->
    Filters = [tenants, resources, resource_types],
    Context = own(Filters, Options),
    Body =
        #{
            atom_to_binary(Name) => names(Values, atom_to_binary(Name))
         || Name := Values <- maps:with(Filters, Options)
        },
    context(Settings, Context, ~"context", Body#{~"user" => user(User, ~"user")}).

-spec authorized_query(permitio_config:settings(), Action, Resource, Options) -> json_map() when
    Action :: term(), Resource :: term(), Options :: term().
authorized_query(Settings, Action, Resource, Options) ->
    context(Settings, own(Options), ~"context", #{
        ~"action" => asked(Action, ~"action"),
        ~"resource" => resource(Settings, Resource, ~"resource", one_tenant)
    }).

%% A proxy in front of several PDPs reads it. A header cannot hold every key.
-spec tenant_header(json_map()) -> [{binary(), binary()}].
tenant_header(#{~"resource" := #{~"tenant" := Tenant}}) ->
    tenant_header(#{~"tenant" => Tenant});
tenant_header(#{~"tenant" := Tenant}) ->
    case re:run(Tenant, ~"^[!-~]+$", [{capture, none}, dollar_endonly]) of
        match -> [{~"X-Tenant-ID", Tenant}];
        nomatch -> []
    end.

%%% Parts of a request

%% A text that decides, so it cannot be blank.
-spec asked(term(), Path :: iodata()) -> binary().
asked(Value, Path) ->
    permitio_codec:not_blank(permitio_codec:text(permitio_hidden:reveal(Value), Path), Path).

%% The guard is false for an improper list, and is_list/1 is not.
-spec list(term(), Name :: iodata()) -> ok.
list(Value, _) when length(Value) >= 0 -> ok;
list(_, Name) -> permitio_codec:refuse(Name, ~"must be a list").

%% Calls the function for each item with the path of the item.
-spec indexed(fun((Item, Path :: iodata()) -> Result), [Item], Path :: iodata()) -> [Result].
indexed(Read, Items, Path) ->
    [
        Read(Item, permitio_codec:at_index(Path, Index))
     || {Index, Item} <- lists:enumerate(0, Items)
    ].

%% A key that is wrong is named before one that is missing, because it can be the same one.
-spec fields(Needed :: [atom()], Optional :: [atom()], term(), Path :: iodata()) -> ok.
fields(Needed, Optional, Map, Path) ->
    ok = permitio_codec:known(Needed ++ Optional, Map, Path),
    case [Key || Key <- Needed, not is_map_key(Key, Map)] of
        [] -> ok;
        [Key | _] -> permitio_codec:refuse(Path, [~"needs the field ", atom_to_binary(Key)])
    end.

%% The context in the options of a call.
-spec own(Options :: term()) -> term().
own(Options) ->
    own([], Options).

own(More, Options) ->
    is_map(Options) orelse permitio_codec:refuse(~"the options", ~"must be a map"),
    ok = permitio_codec:known([context | More], Options, ~"the map of options"),
    maps:get(context, Options, #{}).

%% The keys of users, and the IDs of subjects, that the caller gave as hidden values. The PDP can
%% repeat one in an error.
-spec hidden_keys([User :: term()]) -> [permitio_redact:secret()].
hidden_keys(Users) ->
    Keys = [key(User) || User <- Users],
    [{whole, permitio_hidden:reveal(Key)} || Key <- Keys, is_function(Key, 0)].

key(#{key := Key}) -> Key;
key(#{id := Id}) -> Id;
key(Key) -> Key.

user(Key, Path) when is_binary(Key); is_function(Key, 0) ->
    #{~"key" => asked(Key, Path)};
user(User, Path) when is_map(User) ->
    Names = [email, first_name, last_name],
    ok = fields([key], [attributes | Names], User, Path),
    %% What the SDK reads has null for a name that is not set.
    Given =
        #{
            atom_to_binary(Name) => permitio_codec:text(Text, permitio_codec:at(Path, Name))
         || Name := Value <- maps:with(Names, User),
            Text <- [permitio_hidden:reveal(Value)],
            Text =/= null
        },
    maps:merge(
        Given#{~"key" => asked(map_get(key, User), permitio_codec:at(Path, key))},
        free(attributes, User, Path)
    );
user(_, Path) ->
    permitio_codec:refuse(
        Path, ~"must be text as a binary, such as ~\"alice\", or a map with a key"
    ).

-spec resource(permitio_config:settings(), term(), Path :: iodata(), form()) -> json_map().
resource(Settings, Text, Path, Form) when is_binary(Text) ->
    Resource =
        case binary:split(permitio_codec:text(Text, Path), ~":") of
            [Type] -> #{type => Type};
            [Type, Key] -> #{type => Type, key => Key}
        end,
    resource(Settings, Resource, Path, Form);
resource(#{default_tenant := Default}, Resource, Path, Form) when is_map(Resource) ->
    ok = fields([type], [key, tenant, attributes, context], Resource, Path),
    Texts =
        #{
            atom_to_binary(Name) => asked(Value, permitio_codec:at(Path, Name))
         || Name := Value <- maps:with([key, tenant], Resource)
        },
    Type = resource_type(map_get(type, Resource), permitio_codec:at(Path, type)),
    Parts = [free(Name, Resource, Path) || Name <- [attributes, context]],
    Json = lists:foldl(fun maps:merge/2, Texts#{~"type" => Type}, Parts),
    tenant(maps:get(~"tenant", Json, Default), Json, Path, Form);
resource(_, _, Path, _) ->
    permitio_codec:refuse(
        Path, ~"must be text as a binary, such as ~\"document:report-7\", or a map with a type"
    ).

tenant(none, _, Path, one_tenant) ->
    permitio_codec:refuse(Path, ~"has no tenant, and the client has no default tenant");
tenant(none, Json, _, all_tenants) ->
    Json;
tenant(Tenant, Json, _, all_tenants) ->
    Json#{~"tenant" => Tenant};
tenant(Tenant, Json, _, one_tenant) ->
    Context = maps:get(~"context", Json, #{}),
    Json#{~"tenant" => Tenant, ~"context" => maps:merge(#{~"tenant" => Tenant}, Context)}.

-spec resource_type(term(), Path :: iodata()) -> binary().
resource_type(Value, Path) ->
    Type = asked(Value, Path),
    binary:match(Type, ~":") =:= nomatch orelse
        permitio_codec:refuse(Path, ~"has a colon. Give only the type"),
    Type.

%% This field of a map as JSON, or an empty map if there is nothing to send.
-spec free(Name :: atom(), #{atom() => term()}, Path :: iodata()) -> json_map().
free(Name, Map, Path) ->
    case map(maps:get(Name, Map, #{}), permitio_codec:at(Path, Name)) of
        Empty when map_size(Empty) =:= 0 -> #{};
        Json -> #{atom_to_binary(Name) => Json}
    end.

map(Value, Path) when is_map(Value); is_function(Value, 0) ->
    case permitio_codec:free(Value, Path) of
        #{} = Json -> Json;
        _ -> no_map(Path)
    end;
map(_, Path) ->
    no_map(Path).

-spec no_map(iodata()) -> no_return().
no_map(Path) ->
    permitio_codec:refuse(Path, ~"must be a map").

%% Leaving the filter out asks for everything, so nothing else may count as that.
names(Values, Name) when length(Values) > 0 ->
    indexed(fun asked/2, Values, Name);
names(_, Name) ->
    permitio_codec:refuse(
        Name, ~"must be a list with at least one text. Leave it out to ask for all"
    ).

%% Adds the context of the client, merged with that of the call, which wins at every depth.
-spec context(permitio_config:settings(), Own :: term(), Path :: iodata(), json_map()) ->
    json_map().
context(#{context := Shared}, Own, Path, Body) ->
    case merged(permitio_hidden:reveal(Shared), map(Own, Path)) of
        Empty when map_size(Empty) =:= 0 -> Body;
        Context -> Body#{~"context" => Context}
    end.

merged(Shared, Own) ->
    maps:merge_with(
        fun
            (_, #{} = Before, #{} = After) -> merged(Before, After);
            (_, _, After) -> After
        end,
        Shared,
        Own
    ).

%%% Replies

%% Only the JSON values true and false are a decision.
-spec decision(Field :: binary(), json(), Path :: iodata()) -> boolean().
decision(Field, Json, Path) ->
    case Json of
        #{Field := true} ->
            true;
        #{Field := false} ->
            false;
        _ ->
            permitio_codec:unexpected(
                Path, [~"is no decision: its field ", Field, ~" is not true or false"]
            )
    end.

%% One decision for each check, in the same order.
-spec decisions(json(), Asked :: pos_integer()) -> [boolean()].
decisions(#{~"allow" := Items}, Asked) when is_list(Items) ->
    ok = counted(Items, Asked, ~"checks"),
    indexed(fun(Item, Path) -> decision(~"allow", Item, Path) end, Items, ~"allow");
decisions(_, _) ->
    permitio_codec:unexpected(~"", ~"has no list of decisions in its field allow").

-spec counted([json()], Asked :: pos_integer(), What :: binary()) -> ok.
counted(Items, Asked, _) when length(Items) =:= Asked ->
    ok;
counted(Items, Asked, What) ->
    permitio_codec:unexpected(~"", [
        [~"has ", integer_to_binary(length(Items)), ~" decisions for "],
        [integer_to_binary(Asked), $\s, What],
        ~". If you run the PDP yourself, check its version and its logs",
        [
            ~". A container older than 0.9.0 gives none until its policy is loaded"
         || Items =:= [], What =:= ~"checks"
        ]
    ]).

%% A policy of the customer can list a tenant that it denies.
-spec allowed_tenants(json()) -> [permitio:tenant_details()].
allowed_tenants(#{~"allowed_tenants" := Items}) when is_list(Items) ->
    lists:append(indexed(fun allowed_tenant/2, Items, ~"allowed_tenants"));
allowed_tenants(_) ->
    permitio_codec:unexpected(~"allowed_tenants", ~"is not a list").

allowed_tenant(Item, Path) ->
    IsAllowed = decision(~"allow", Item, Path),
    Tenant = tenant_details(
        maps:get(~"tenant", Item, null), permitio_codec:at(Path, ~"tenant")
    ),
    [Tenant || IsAllowed].

-spec user_tenants(json()) -> [permitio:tenant_details()].
user_tenants(Items) when is_list(Items) ->
    indexed(fun tenant_details/2, Items, ~"");
user_tenants(_) ->
    permitio_codec:unexpected(~"", ~"is not a list").

tenant_details(#{~"key" := Key} = Tenant, Path) when is_binary(Key) ->
    #{key => Key, attributes => attributes(Tenant, Path)};
tenant_details(_, Path) ->
    permitio_codec:unexpected(Path, ~"has no key").

resource_details(#{~"key" := Key, ~"type" := Type} = Resource, Path) when
    is_binary(Key), is_binary(Type)
->
    #{key => Key, type => Type, attributes => attributes(Resource, Path)};
resource_details(_, Path) ->
    permitio_codec:unexpected(Path, ~"has no type and key").

attributes(Item, Path) ->
    case maps:get(~"attributes", Item, null) of
        null -> permitio_hidden:wrap(#{});
        #{} = Attributes -> permitio_hidden:wrap(Attributes);
        _ -> permitio_codec:unexpected(permitio_codec:at(Path, ~"attributes"), ~"is not a map")
    end.

-spec permissions(json()) -> #{binary() => permitio:object_permissions()}.
permissions(#{} = Objects) ->
    maps:map(fun(_, Object) -> object(Object) end, Objects);
permissions(_) ->
    permitio_codec:unexpected(~"", ~"is not a map").

object(#{~"permissions" := Permissions} = Object) ->
    Optional = fun(Name, Default, Read) ->
        case maps:get(Name, Object, null) of
            null -> Default;
            Value -> Read(Value, Name)
        end
    end,
    #{
        permissions => texts(Permissions, ~"permissions"),
        roles => Optional(~"roles", [], fun texts/2),
        tenant => Optional(~"tenant", null, fun tenant_details/2),
        resource => Optional(~"resource", null, fun resource_details/2)
    };
object(_) ->
    permitio_codec:unexpected(~"an entry", ~"has no permissions").

texts(Values, Path) ->
    permitio_codec:from_json({list, string}, Values, Path).

%% A user without an assignment is left out.
-spec authorized_users(json()) -> permitio:authorized_users().
authorized_users(#{~"resource" := Resource, ~"tenant" := Tenant, ~"users" := #{} = Users}) when
    is_binary(Resource), is_binary(Tenant)
->
    Read = maps:map(fun(_, Items) -> assignments(Items) end, Users),
    #{
        resource => Resource,
        tenant => Tenant,
        users => maps:filter(fun(_, Items) -> Items =/= [] end, Read)
    };
authorized_users(_) ->
    permitio_codec:unexpected(~"", ~"has no resource, tenant and users").

assignments(Items) when is_list(Items) ->
    [assignment(Item, [user, tenant, resource, role]) || Item <- Items];
assignments(_) ->
    permitio_codec:unexpected(~"an entry of users", ~"is not a list").

assignment(#{} = Item, Names) ->
    #{
        Name =>
            case Item of
                #{Text := Value} when is_binary(Value) -> Value;
                #{} -> permitio_codec:unexpected(~"an assignment", [~"has no ", Text])
            end
     || Name <- Names, Text <- [atom_to_binary(Name)]
    };
assignment(_, _) ->
    permitio_codec:unexpected(~"an assignment", ~"is not a map").

%% One entry of a list or of a page.
-spec local_role_assignment(json()) -> permitio:local_role_assignment().
local_role_assignment(Item) ->
    Assignment = assignment(Item, [user, role, tenant]),
    case maps:get(~"resource_instance", Item, null) of
        Instance when is_binary(Instance); Instance =:= null ->
            Assignment#{resource_instance => Instance};
        _ ->
            permitio_codec:unexpected(~"resource_instance", ~"is not text")
    end.
