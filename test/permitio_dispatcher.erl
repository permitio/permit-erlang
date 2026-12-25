-module(permitio_dispatcher).
-moduledoc false.
%% Calls the SDK with the names of the API: `users.assignRole`, with the arguments in the form of
%% api-specs/conformance/README.md. This is the only module that knows this form. It uses no other
%% module of the tests, and reads api-specs/ir.json in the current folder.
%%
%% A function returns `{error, Text}` for a mistake in what it got, such as an unknown name, and
%% throws `{unsupported, Reason}` for a value that Erlang does not have.

-export([open/1, open/2, dispatch/3, dispatch/4, iterate/4, iterate/5]).
-export_type([args/0, apply/0, failure/0]).

-type json() :: json:decode_value().
%% With the keys `path`, `query`, `body` and `token`.
-type args() :: #{binary() => json()}.
%% Makes the call of the SDK, so that a caller can measure it, or see what it returned.
-type apply() :: fun((module(), atom(), [term()]) -> term()).
%% `kind`, `message`, and what else the error of the SDK has.
-type failure() :: {fail, #{atom() => json()}}.

%% A client with the settings of a case.
-spec open(#{binary() => json()}) -> {ok, permitio:client()} | failure() | {error, binary()}.
open(Settings) ->
    open(Settings, fun erlang:apply/3).

-spec open(#{binary() => json()}, apply()) ->
    {ok, permitio:client()} | failure() | {error, binary()}.
open(Settings, Apply) ->
    maybe
        {ok, Options} ?=
            checked(fun() ->
                maps:from_list(
                    lists:append([setting(Name, Value) || Name := Value <- Settings])
                )
            end),
        {error, #{} = Error} ?= Apply(permitio, start_link, [Options]),
        {fail, failure(Error)}
    end.

-spec dispatch(permitio:client(), Do :: binary(), args()) ->
    {ok, json()} | failure() | {error, binary()}.
dispatch(Client, Do, Args) ->
    dispatch(Client, Do, Args, fun erlang:apply/3).

-spec dispatch(permitio:client(), Do :: binary(), args(), apply()) ->
    {ok, json()} | failure() | {error, binary()}.
dispatch(Client, Do, Args, Apply) ->
    maybe
        {ok, {Operation, Arguments}} ?= checked(fun() -> arguments(Do, Args) end),
        case Apply(module_of(Do), function(Do), [Client | Arguments]) of
            ok -> {ok, null};
            {ok, Result} -> {ok, result(Do, Operation, Result)};
            {error, Error} -> {fail, failure(Error)}
        end
    end.

-spec iterate(permitio:client(), Do :: binary(), args(), Take :: non_neg_integer() | null) ->
    {ok, [json()], Done :: boolean()} | failure() | {error, binary()}.
iterate(Client, Do, Args, Take) ->
    iterate(Client, Do, Args, Take, fun erlang:apply/3).

%% The first items of the iterator, or all with `null`, and whether it ended. It reads no page after
%% the one with the last item.
-spec iterate(permitio:client(), Do, args(), Take, apply()) ->
    {ok, [json()], Done :: boolean()} | failure() | {error, binary()}
when
    Do :: binary(), Take :: non_neg_integer() | null.
iterate(Client, Do, Args, Take, Apply) ->
    maybe
        {ok, {Name, Operation, Arguments}} ?=
            checked(fun() ->
                {Operation, Arguments} = arguments(Do, Args),
                {iterator(Do, Operation), Operation, Arguments}
            end),
        Iterator = Apply(module_of(Do), Name, [Client | Arguments]),
        {ok, Items, Done} ?= read(Iterator, Take, [], Apply),
        #{~"reply" := #{~"result" := #{~"items" := Type}}} = Operation,
        {ok, [json(Type, Item) || Item <- Items], Done}
    end.

read(Iterator, Take, Found, Apply) ->
    case length(Found) of
        Count when is_integer(Take), Count >= Take ->
            {ok, lists:sublist(lists:reverse(Found), Take), false};
        _ ->
            case Apply(permitio_pages, next, [Iterator]) of
                {ok, Items, Rest} -> read(Rest, Take, lists:reverse(Items, Found), Apply);
                done -> {ok, lists:reverse(Found), true};
                {error, Error} -> {fail, failure(Error)}
            end
    end.

checked(Fun) ->
    try
        {ok, Fun()}
    catch
        throw:{mistake, Text} -> {error, Text}
    end.

-spec mistake([binary()]) -> no_return().
mistake(Parts) ->
    throw({mistake, iolist_to_binary(Parts)}).

%% Settings

setting(~"api_key", Key) ->
    [{api_key, value(Key)}];
setting(~"api_url", Url) ->
    [{api_url, value(Url)}];
setting(~"pdp_url", Url) ->
    [{pdp_url, value(Url)}];
setting(~"timeout_ms", Timeout) ->
    [{timeout, Timeout}];
setting(~"api_timeout_ms", Timeout) ->
    [{api_timeout, Timeout}];
setting(~"pdp_timeout_ms", Timeout) ->
    [{pdp_timeout, Timeout}];
setting(~"retry", false) ->
    [{max_retries, 0}];
setting(~"retry", #{~"attempts" := Attempts, ~"backoff_ms" := Backoff}) ->
    [{max_retries, Attempts - 1}, {max_backoff, Backoff}];
setting(~"scope", Scope) ->
    [{scope, named(~"scope", [~"project", ~"environment"], Scope)}];
setting(~"facts_via_pdp", Switch) ->
    [{facts_via_pdp, Switch}];
setting(~"wait_for_sync", #{~"ms" := Wait, ~"policy" := ~"ignore"}) ->
    [{wait_for_sync, {Wait, ignore}}];
setting(~"wait_for_sync", #{~"ms" := Wait, ~"policy" := ~"fail"}) ->
    [{wait_for_sync, {Wait, fail}}];
setting(~"wait_for_sync", #{~"ms" := Wait} = Given) when map_size(Given) =:= 1 ->
    [{wait_for_sync, Wait}];
setting(~"default_tenant", null) ->
    [{default_tenant, none}];
setting(~"default_tenant", Tenant) ->
    [{default_tenant, value(Tenant)}];
setting(~"context", Context) ->
    [{context, value(Context)}];
setting(~"ca_file", File) ->
    [{ca_file, File}];
setting(~"proxy", #{~"url" := Url} = Proxy) when map_size(Proxy) =:= 1 ->
    [{api_proxy, Url}, {pdp_proxy, Url}];
setting(~"proxy", #{~"url" := _, ~"user" := _}) ->
    throw({unsupported, ~"proxy_login"});
setting(~"log", true) ->
    [{logger, fun logger:log/2}];
setting(~"log", false) ->
    [];
setting(Name, _) ->
    mistake([~"no setting ", Name, ~" with this value"]).

%% ir.json

ir() ->
    case persistent_term:get(?MODULE, none) of
        none ->
            {ok, Text} = file:read_file("api-specs/ir.json"),
            #{~"operations" := Operations, ~"models" := Models} = json:decode(Text),
            Ir = #{
                operations =>
                    #{
                        <<Service/binary, ".", Method/binary>> => Operation
                     || #{~"service" := Service, ~"method" := Method} = Operation <- Operations
                    },
                models => #{Name => Fields || #{~"name" := Name, ~"fields" := Fields} <- Models}
            },
            persistent_term:put(?MODULE, Ir),
            Ir;
        Ir ->
            Ir
    end.

%% Two methods have no operation of their own.
operation(~"permit.filterObjects") ->
    #{
        ~"arguments" => [
            #{~"in" => ~"body", ~"key" => Key}
         || Key <- [~"user", ~"action", ~"objects", ~"context"]
        ],
        ~"query" => [],
        ~"reply" => #{~"result" => #{~"kind" => ~"any"}}
    };
operation(~"users.getAssignedRoles") ->
    (operation(~"roleAssignments.list"))#{
        ~"query" := [#{~"name" => ~"user"}, #{~"name" => ~"tenant"}]
    };
operation(Do) ->
    case ir() of
        #{operations := #{Do := Operation}} -> Operation;
        #{} -> mistake([~"no operation ", Do])
    end.

fields(Model) ->
    #{models := #{Model := Fields}} = ir(),
    Fields.

module_of(Do) ->
    case hd(binary:split(Do, ~".")) of
        ~"permit" -> permitio;
        ~"authZen" -> permitio_authzen;
        Service -> binary_to_atom(<<"permitio_", (snake(Service))/binary>>)
    end.

function(Do) ->
    [_, Method] = binary:split(Do, ~"."),
    binary_to_atom(snake(Method)).

iterator(~"users.getAssignedRoles", _) ->
    get_assigned_roles;
iterator(_, #{~"paging" := #{~"iterator" := #{~"name" := Name}}}) ->
    binary_to_atom(snake(Name));
iterator(Do, _) ->
    mistake([Do, ~" has no iterator"]).

snake(Name) ->
    string:lowercase(re:replace(Name, ~"(?<!^)[A-Z]", ~"_&", [global, {return, binary}])).

%% Arguments

arguments(Do, Args) ->
    Operation = operation(Do),
    known(~"arguments", [~"path", ~"query", ~"body", ~"token"], Args, ~"have"),
    check_names(Operation, Args),
    {Operation, in_order(Do, Operation, Args)}.

%% Whatever the case names has to reach the SDK.
check_names(#{~"arguments" := Arguments, ~"query" := Query}, Args) ->
    Keys = fun(In) -> [Key || #{~"in" := Part, ~"key" := Key} <- Arguments, Part =:= In] end,
    known(~"path", Keys(~"path"), maps:get(~"path", Args, #{}), ~"has"),
    known_parameters([Name || #{~"name" := Name} <- Query], maps:get(~"query", Args, #{})),
    case {Keys(~"header"), Args} of
        {[], #{~"token" := _}} -> mistake([~"the arguments have no token"]);
        _ -> ok
    end,
    case {Keys(~"body"), Args} of
        {[], #{~"body" := _}} -> mistake([~"the arguments have no body"]);
        {[null], _} -> ok;
        {Paths, #{~"body" := Body}} -> known(~"body", [], left(Body, Paths), ~"has");
        _ -> ok
    end.

known(What, Names, Map, Verb) ->
    case maps:keys(Map) -- Names of
        [] -> ok;
        [Unknown | _] -> mistake([~"the ", What, ~" ", Verb, ~" no ", Unknown])
    end.

known_parameters(Names, Query) ->
    IsAttribute = lists:member(~"attr_*", Names),
    Plain =
        #{
            Name => Value
         || Name := Value <- Query, not (IsAttribute andalso is_attribute(Name))
        },
    known(~"query", Names, Plain, ~"has").

is_attribute(<<"attr_", _/binary>>) -> true;
is_attribute(_) -> false.

%% What the body has beside the names that arguments read. A point in a key leads into an object,
%% and an empty object says nothing.
left(Body, Keys) ->
    Left = lists:foldl(fun(Key, Map) -> without(names(Key), Map) end, Body, Keys),
    #{Name => Value || Name := Value <- Left, not is_empty(Value)}.

without([Name], Map) ->
    maps:remove(Name, Map);
without([Name | Rest], Map) ->
    case Map of
        #{Name := #{} = Inner} -> Map#{Name := without(Rest, Inner)};
        #{} -> Map
    end.

is_empty(#{} = Map) -> lists:all(fun is_empty/1, maps:values(Map));
is_empty(_) -> false.

names(Key) ->
    binary:split(Key, ~".", [global]).

%% The arguments of the function after the client. The options come last, if there are any.
in_order(~"permit.checkUrl", _, Args) ->
    Request = #{
        method => value(from_body(~"http_method", Args)), url => value(from_body(~"url", Args))
    },
    [user(Args), Request, value(from_body(~"tenant", Args)) | if_any(context(Args))];
in_order(~"permit.getUserPermissions", _, #{~"body" := Body} = Args) ->
    Known = [~"tenants", ~"resources", ~"resource_types", ~"context"],
    [user(Args) | if_any(named(~"body", Known, maps:remove(~"user", Body)))];
in_order(~"permit.filterObjects", _, Args) ->
    ResourceOf = fun(Object) -> typed_model(~"Resource", Object) end,
    [
        user(Args),
        value(from_body(~"action", Args)),
        from_body(~"objects", Args),
        (context(Args))#{resource => ResourceOf}
    ];
in_order(~"users.getAssignedRoles", _, #{~"query" := #{~"user" := User} = Query}) ->
    [value(User) | if_any(options(maps:remove(~"user", Query)))];
in_order(<<"accessRequests.", _/binary>>, #{~"arguments" := Arguments}, Args) ->
    [Config, User, Tenant | Rest] = required(Arguments, Args),
    [#{config => Config, user => User, tenant => Tenant} | Rest ++ if_any(options_of(Args))];
in_order(_, #{~"arguments" := Arguments}, Args) ->
    Optional =
        #{
            binary_to_atom(Name) => argument(Argument, Args)
         || #{~"in" := ~"body", ~"required" := false, ~"name" := Name} = Argument <- Arguments,
            is_given(Argument, Args)
        },
    required(Arguments, Args) ++ if_any(maps:merge(Optional, options_of(Args))).

if_any(Options) when map_size(Options) =:= 0 -> [];
if_any(Options) -> [Options].

required(Arguments, Args) ->
    [argument(Argument, Args) || #{~"required" := true} = Argument <- Arguments].

is_given(#{~"key" := Key}, #{~"body" := Body}) -> is_map_key(Key, Body);
is_given(_, _) -> false.

argument(#{~"in" := ~"path", ~"key" := Key}, Args) ->
    case Args of
        #{~"path" := #{Key := Value}} -> value(Value);
        #{} -> mistake([~"the path needs ", Key])
    end;
argument(#{~"in" := ~"header"}, Args) ->
    case Args of
        #{~"token" := Token} -> value(Token);
        #{} -> mistake([~"the arguments need a token"])
    end;
argument(#{~"in" := ~"body", ~"key" := null, ~"type" := Type}, Args) ->
    case Args of
        #{~"body" := Body} -> typed(Type, Body);
        #{} -> mistake([~"the arguments need a body"])
    end;
argument(#{~"in" := ~"body", ~"key" := Key, ~"type" := Type}, Args) ->
    typed(Type, from_body(Key, Args)).

from_body(Key, Args) ->
    lists:foldl(
        fun(Name, Object) ->
            case Object of
                #{Name := Value} -> Value;
                _ -> mistake([~"the body needs ", Key])
            end
        end,
        maps:get(~"body", Args, #{}),
        names(Key)
    ).

user(Args) ->
    typed_model(~"User", from_body(~"user", Args)).

context(#{~"body" := #{~"context" := Context}}) -> #{context => value(Context)};
context(_) -> #{}.

options_of(Args) ->
    options(maps:get(~"query", Args, #{})).

%% The names were checked before, so they are those of ir.json.
options(Query) ->
    Attributes = #{Name => value(Value) || <<"attr_", Name/binary>> := Value <- Query},
    Named = maps:from_list([
        option(Name, value(Value))
     || Name := Value <- Query, not is_attribute(Name)
    ]),
    maps:merge(Named, #{attributes => Attributes || map_size(Attributes) > 0}).

option(~"missing_user_policy", Policy) -> {missing_users, Policy};
option(~"wait", Seconds) when is_number(Seconds) -> {wait, round(Seconds * 1000)};
option(Name, Value) -> {binary_to_atom(Name), Value}.

%% Values of a case

%% With atoms as the keys of a model. A value of another type goes to the SDK as it is.
typed(#{~"kind" := ~"model", ~"name" := Model}, Value) ->
    typed_model(Model, Value);
typed(#{~"kind" := ~"list", ~"items" := Type}, Values) when is_list(Values) ->
    [typed(Type, Value) || Value <- Values];
typed(#{~"kind" := ~"map", ~"values" := Type}, #{} = Values) ->
    case is_mark(Values) of
        true -> value(Values);
        false -> #{Name => typed(Type, Value) || Name := Value <- Values}
    end;
typed(_, Value) ->
    value(Value).

%% The SDK takes an action as its name, and the tenant of a resource as a field of its own.
typed_model(~"AuthZenAction", #{~"name" := Name} = Action) when map_size(Action) =:= 1 ->
    value(Name);
typed_model(~"AuthZenResource", #{~"properties" := #{~"tenant" := Tenant} = Given} = Resource) ->
    Rest =
        case maps:remove(~"tenant", Given) of
            None when map_size(None) =:= 0 -> maps:remove(~"properties", Resource);
            Properties -> Resource#{~"properties" := Properties}
        end,
    (typed_model(~"AuthZenResource", Rest))#{tenant => value(Tenant)};
typed_model(Model, #{} = Value) ->
    case is_mark(Value) of
        true ->
            value(Value);
        false ->
            Known = #{Name => {Key, Type} || {Name, Key, Type} <- names_of(Model)},
            maps:from_list([
                case Known of
                    #{Name := {Key, Type}} -> {binary_to_atom(Key), typed(Type, Given)};
                    #{} -> mistake([Model, ~" has no ", Name])
                end
             || Name := Given <- Value
            ])
    end;
typed_model(_, Value) ->
    value(Value).

%% The name of each field in the API and in the SDK, and its type.
names_of(Model) ->
    [
        {Name, Key, Type}
     || #{~"name" := Name, ~"sdk_name" := Key, ~"type" := Type} <- fields(Model)
    ].

named(What, Known, Map) ->
    known(What, Known, Map, ~"has"),
    #{binary_to_atom(Name) => value(Value) || Name := Value <- Map}.

is_mark(Map) ->
    case maps:keys(Map) of
        [<<"$", _/binary>>] -> true;
        _ -> false
    end.

value(#{} = Map) ->
    case is_mark(Map) of
        true -> marked(maps:to_list(Map));
        false -> #{Name => value(Value) || Name := Value <- Map}
    end;
value([_ | _] = List) ->
    [value(Value) || Value <- List];
value(Value) ->
    Value.

marked([{~"$int", Digits}]) ->
    binary_to_integer(Digits);
marked([{~"$float", Text}]) when Text =:= ~"nan"; Text =:= ~"inf"; Text =:= ~"-inf" ->
    throw({unsupported, ~"finite_numbers"});
marked([{~"$float", Text}]) ->
    float(json:decode(Text));
marked([{~"$bytes", Base64}]) ->
    base64:decode(Base64);
marked([{~"$data", Data}]) ->
    #{Name => value(Value) || Name := Value <- Data};
marked([{Mark, _}]) ->
    mistake([~"no mark ", Mark]).

%% Results

result(~"users.sync", #{~"reply" := #{~"result" := Type}}, #{user := User, created := Created}) ->
    #{~"user" => json(Type, User), ~"created" => Created};
result(~"permit.getScope", _, Scope) ->
    Scope;
result(_, #{~"reply" := #{~"result" := Type}}, Result) ->
    json(Type, Result).

%% With the names of the API, and with the values that the SDK hides.
json(Type, Value) when is_function(Value, 0) ->
    json(Type, permitio:reveal(Value));
json(#{~"kind" := ~"page", ~"items" := Type}, #{items := Items} = Page) ->
    Page#{items := [json(Type, Item) || Item <- Items]};
json(#{~"kind" := ~"list", ~"items" := Type}, Items) when is_list(Items) ->
    [json(Type, Item) || Item <- Items];
json(#{~"kind" := ~"map", ~"values" := Type}, #{} = Values) ->
    as_data(#{Name => json(Type, Value) || Name := Value <- Values});
json(#{~"kind" := ~"model", ~"name" := Model}, #{} = Value) ->
    Known = #{binary_to_atom(Key) => {Name, Type} || {Name, Key, Type} <- names_of(Model)},
    maps:from_list([
        case Known of
            #{Key := {Name, Type}} -> {Name, json(Type, Item)};
            #{} -> {atom_to_binary(Key), json(any, Item)}
        end
     || Key := Item <- Value
    ]);
json(_, #{} = Values) ->
    as_data(#{Name => json(any, Value) || Name := Value <- Values});
json(_, [_ | _] = Items) ->
    [json(any, Item) || Item <- Items];
json(_, Value) ->
    Value.

%% Free data can look like a mark.
as_data(Map) ->
    case is_mark(Map) of
        true -> #{~"$data" => Map};
        false -> Map
    end.

failure(#{additional_info := Details} = Error) ->
    (failure(maps:remove(additional_info, Error)))#{details => permitio:reveal(Details)};
failure(Error) ->
    maps:with([kind, status, code, request_id, message], Error).
