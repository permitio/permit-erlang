-module(permitio_call).
-moduledoc false.
%% Makes one call in the process of the caller: what to send, the attempts and the reply.

-export([run/2, page/2, all/2, nothing/3, scope/1, with_deadline/2]).
-export([look_up_scope/3, report/3]).
-export_type([request/0]).

-type request() :: #{
    %% The name in ir.json.
    operation := binary(),
    method := get | post | put | patch | delete,
    %% With names in braces. Those of the project and the environment can miss in `args`.
    path := binary(),
    args => #{atom() => term()},
    %% The table, and what the caller gave.
    options => {[permitio_options:option()], term()},
    %% The name is for messages.
    body =>
        {permitio_model_specs:type(), Name :: binary(), term()}
        | fun((permitio_config:settings()) -> permitio_json:json()),
    %% The body is an object with only this name.
    field => binary(),
    %% More to refuse, once the body is made.
    check => fun((permitio_json:json()) -> term()),
    %% Without it, the content of the reply is not read.
    reply =>
        permitio_model_specs:type()
        | {items, Field :: binary(), permitio_model_specs:type()}
        | fun((permitio_json:json(), 200..299) -> term())
        %% One item of a page.
        | fun((permitio_json:json()) -> term()),
    %% `facts` is the API, or the PDP if the client says so.
    server => api | facts | pdp,
    %% The second form has another rule for a body with this value.
    resend =>
        permitio_retry:rule()
        | {permitio_retry:rule(), {Field :: binary(), Value :: binary(), permitio_retry:rule()}},
    %% The PDP can hold its answer until it has the change.
    waits => true,
    container_only => true,
    private_reply => permitio_error:private_reply(),
    %% A credential in place of the API key.
    token => term(),
    headers => fun((permitio_json:json()) -> [{binary(), binary()}]),
    %% Credentials in the body that no table marks as secret.
    secrets => fun((permitio_json:json()) -> [permitio_redact:secret()]),
    max_per_page => pos_integer()
}.

-define(FACTS, "/v2/facts/{proj_id}/{env_id}").
-define(SCOPE_OPERATION, ~"get_api_key_scope").
-define(FIRST_ATTEMPT, #{attempt => 1, unclear => false}).
%% How long a call waits for the settings, before it knows its own time limit.
-define(SETTINGS_TIME, 30000).

%% Returns `ok` for a request without `reply`.
-spec run(permitio:client(), request()) -> ok | {ok, term()} | {error, permitio:error()}.
run(Client, #{operation := Operation} = Request) ->
    start(Client, Operation, fun(Start) ->
        case attempt(prepare(Request, Start), ?FIRST_ATTEMPT) of
            {late, _, Error} -> {error, Error};
            Result -> Result
        end
    end).

%% One page. `reply` is the type of an item, or a function that reads one.
-spec page(permitio:client(), request()) ->
    {ok, permitio_pages:page(term())} | {error, permitio:error()}.
page(Client, #{options := {Table, Options}, reply := Item} = Request) ->
    With =
        case Options of
            #{} -> maps:merge(#{page => 1}, Options);
            _ -> Options
        end,
    run(Client, Request#{
        options := {Table ++ [{page, count}, {per_page, count}], With},
        reply := fun(Json, _) -> read_page(Item, Json) end
    });
page(Client, Request) ->
    page(Client, Request#{options => {[], #{}}}).

%% All pages from the one that the caller names, as large as the API allows or the caller wants.
%% Wrong options are an error of the first page.
-spec all(permitio:client(), request()) -> permitio_pages:iterator(term()).
all(Client, Request) ->
    {Table, Given} = maps:get(options, Request, {[], #{}}),
    Largest = maps:get(max_per_page, Request, 100),
    Options = sized(permitio_hidden:reveal(Given), Largest),
    First =
        case Options of
            #{page := Page} when is_integer(Page), Page > 0 -> Page;
            _ -> 1
        end,
    Counted = lists:keydelete(include_total_count, 1, Table),
    Read = fun(Number) ->
        page(Client, Request#{options => {Counted, numbered(Options, Number)}})
    end,
    permitio_pages:iterator(Read, First).

sized(#{per_page := Size} = Options, Largest) when is_integer(Size), Size > 0 ->
    Options#{per_page := min(Size, Largest)};
sized(#{} = Options, Largest) when not is_map_key(per_page, Options) ->
    Options#{per_page => Largest};
sized(Options, _) ->
    Options.

numbered(#{page := Page} = Options, Number) when is_integer(Page), Page > 0 ->
    Options#{page := Number};
numbered(#{} = Options, Number) when not is_map_key(page, Options) ->
    Options#{page => Number};
numbered(Options, _) ->
    Options.

%% The answer for an empty list of questions, if nothing is wrong with the rest and the client runs.
-spec nothing(permitio:client(), Operation :: binary(), Check :: fun(() -> term())) ->
    {ok, []} | {error, permitio:error()}.
nothing(Client, Operation, Check) ->
    start(Client, Operation, fun(_) ->
        _ = Check(),
        {ok, []}
    end).

%% The scope that the calls of this client or view use.
-spec scope(permitio:client()) -> {ok, permitio:scope()} | {error, permitio:error()}.
scope(Client) ->
    start(Client, ?SCOPE_OPERATION, fun(#{settings := Settings} = Start) ->
        {Deadline, Limit} = ends(api, 0, Start),
        Context = context(?SCOPE_OPERATION, api, Limit, Settings),
        {ok, scope_of(Start#{deadline => Deadline, context => Context})}
    end).

%% A view whose calls all end at one time: the pages of a search are one call.
-spec with_deadline(permitio:client(), #{operation := binary(), server := api | pdp}) ->
    {ok, permitio:client()} | {error, permitio:error()}.
with_deadline(Client, #{operation := Operation, server := Kind}) ->
    start(Client, Operation, fun(Start) ->
        {ok, permitio_client:with(Client, #{deadline => ends(Kind, 0, Start)})}
    end).

%% Called by the process that the client starts for the lookup. `late`: another attempt can help,
%% but this deadline comes before the end of the wait for it.
-spec look_up_scope(pid(), permitio_config:settings(), Deadline :: integer()) ->
    {ok, permitio:scope()}
    | {error, timeout | permitio:error()}
    | {late, WaitMs :: non_neg_integer(), permitio:error()}.
look_up_scope(Client, Settings, Deadline) ->
    Started = now_ms(),
    Request = #{
        operation => ?SCOPE_OPERATION,
        method => get,
        path => ~"/v2/api-key/scope",
        reply => fun(Json, _) -> read_scope(Json) end
    },
    Start = #{
        client => Client,
        view => #{deadline => {Deadline, max(1, Deadline - Started)}},
        settings => Settings,
        started => Started
    },
    case attempt(prepare(Request, Start), ?FIRST_ATTEMPT) of
        %% Each caller that waits has its own time limit for the message.
        {error, #{kind := timeout}} -> {error, timeout};
        Result -> Result
    end.

read_scope(#{~"organization_id" := Organization} = Json) when is_binary(Organization) ->
    Project = part(~"project_id", Json),
    Environment = part(~"environment_id", Json),
    Project =/= null orelse Environment =:= null orelse
        permitio_codec:unexpected(~"project_id", ~"is not there, but environment_id is"),
    #{project => Project, environment => Environment};
read_scope(_) ->
    permitio_codec:unexpected(~"organization_id", ~"is not there as text").

part(Name, Json) ->
    case maps:get(Name, Json, null) of
        null -> null;
        Part when is_binary(Part) -> path_part(Name, Part);
        _ -> permitio_codec:unexpected(Name, ~"is not text")
    end.

%% A key that no path can have is a mistake of the reply, and not of the caller.
path_part(Name, Part) ->
    try
        permitio_url:check(Name, Part, strict)
    catch
        throw:{invalid_argument, Text} -> throw({unexpected_response, Text})
    end.

%% A crash in the function of the caller changes no result.
-spec report(permitio_config:settings(), logger:level(), map()) -> ok.
report(#{logger := none}, _, _) ->
    ok;
report(#{logger := Logger}, Level, Report) ->
    try
        _ = Logger(Level, Report),
        ok
    catch
        _:_ -> ok
    end.

%% The start of every call

%% What is thrown below becomes an error map here.
start(Client, Operation, Fun) ->
    Started = now_ms(),
    try
        {Ref, View} = opened(Client),
        Patience = min(?SETTINGS_TIME, maps:get(timeout, View, ?SETTINGS_TIME)),
        case permitio_client:settings(Ref, Patience) of
            {ok, Settings} ->
                Fun(#{client => Ref, view => View, settings => Settings, started => Started});
            {error, closed} ->
                {error, closed(Operation)};
            {error, timeout} ->
                {error,
                    permitio_error:new(
                        timeout, Operation, ~"the process of the client did not answer in time"
                    )}
        end
    catch
        throw:{invalid_argument, Text} ->
            {error, permitio_error:new(invalid_argument, Operation, Text)};
        throw:{failed, Error} ->
            {error, Error}
    end.

opened(Client) ->
    case permitio_client:open(Client) of
        {ok, Ref, View} ->
            {Ref, maps:map(fun checked/2, View)};
        {error, wrong} ->
            permitio_codec:refuse(
                ~"the client", ~"must be a process of this node, its name or a view"
            )
    end.

%% A view is not checked when it is made. So each call checks all of it, also what it does not use.
checked(timeout, Timeout) -> permitio_config:time(Timeout, ~"the timeout");
checked(scope, Scope) -> permitio_config:scope(Scope, ~"scope");
checked(wait_for_sync, Wait) -> permitio_config:sync_wait(Wait, ~"wait_for_sync");
checked(deadline, Deadline) -> Deadline.

closed(Operation) ->
    permitio_error:new(closed, Operation, ~"the client is not running").

%% When the call ends, and its time limit for a message.
ends(_, _, #{view := #{deadline := Shared}}) ->
    Shared;
ends(Kind, Wait, #{view := View, settings := #{timeouts := Timeouts}, started := Started}) ->
    Own = maps:get(timeout, View, maps:get(Kind, Timeouts)),
    %% Again, because both parts can be long and the VM has a limit for one wait.
    Limit = permitio_config:time(Own + Wait, ~"the timeout"),
    {Started + Limit, Limit}.

%% What an error says about the call.
context(Operation, Kind, Limit, Settings) ->
    #{secrets := Secrets, Kind := Server} = Settings,
    #{
        operation => Operation,
        server => Server,
        limit => Limit,
        secrets => Secrets,
        container_only => false
    }.

%% What to send

%% Everything that can be refused is refused here, before a byte is sent.
prepare(Request, #{settings := Settings, view := View} = Start) ->
    #{operation := Operation, method := Method} = Request,
    #{server := Kind, path := Path, mode := Mode} = Route = route(Request, View, Settings),
    {Json, Body} = body(Request, Settings),
    ok = check(Request, Json),
    Args = args(Request, Mode),
    {Query, OptionWait} = options(Request),
    {Deadline, Limit} = ends(timeout_of(Request), maps:get(wait, Route) + OptionWait, Start),
    Token = token(Request),
    #{Kind := #{path := Base} = Server} = Settings,
    Verb = string:uppercase(atom_to_binary(Method)),
    Headers = lists:append([
        headers(Verb, Server, Body), maps:get(headers, Route), own_headers(Request, Json)
    ]),
    #{secrets := KeySecrets} =
        Context = maps:merge(
            context(Operation, Kind, Limit, Settings), maps:with([private_reply], Request)
        ),
    Call = Start#{
        deadline => Deadline,
        server => Kind,
        rule => rule(Request, Json),
        reply => maps:get(reply, Request, none),
        report => #{method => Verb, route => Path},
        %% Without a body, the path names all that can be missing.
        is_plain_delete => Method =:= delete andalso Body =:= none,
        context => Context#{
            secrets := KeySecrets ++ maps:values(Token) ++ secrets(Request, Json),
            container_only := is_map_key(container_only, Request) orelse Mode =:= strict
        }
    },
    Filled = permitio_url:path(Path, scoped(Args, Path, Call), Mode),
    Call#{
        request => Token#{
            method => Verb,
            target => <<Base/binary, Filled/binary, Query/binary>>,
            headers => Headers,
            body => [Body || Body =/= none]
        }
    }.

%% Facts have the time limit of the API, also through the PDP, which sends them on to the API.
timeout_of(#{server := pdp}) -> pdp;
timeout_of(_) -> api.

%% Where the call goes, and what a wait for the PDP adds.
route(#{server := facts, path := <<?FACTS, Rest/binary>>} = Request, View, Settings) ->
    #{facts_via_pdp := ViaPdp} = Settings,
    HasWait = is_map_key(wait_for_sync, View),
    refuse_if(HasWait andalso not ViaPdp, ~"the client", [
        ~"cannot wait for sync, because its facts do not go through the PDP. Give start_link the ",
        ~"option facts_via_pdp"
    ]),
    refuse_if(HasWait andalso not is_map_key(waits, Request), ~"the PDP", [
        ~"cannot wait for this call. Make it with the client, and not with the view of ",
        ~"wait_for_sync"
    ]),
    refuse_if(ViaPdp andalso is_map_key(scope, View), ~"the scope of with_scope", [
        ~"cannot be used, because facts go through the PDP, which has one environment"
    ]),
    case ViaPdp of
        true ->
            {Wait, Headers} = sync(Request, View, Settings),
            #{
                server => pdp,
                path => <<"/facts", Rest/binary>>,
                mode => strict,
                wait => Wait,
                headers => Headers
            };
        false ->
            route(Request#{server := api}, View, Settings)
    end;
route(#{path := Path} = Request, _, _) ->
    Server = maps:get(server, Request, api),
    #{server => Server, path => Path, mode => lenient, wait => 0, headers => []}.

refuse_if(true, What, Problem) -> permitio_codec:refuse(What, Problem);
refuse_if(false, _, _) -> ok.

%% The wait of a view comes before the one of the client, and has its policy if it names none.
sync(#{waits := true}, #{wait_for_sync := {Wait, default}}, #{wait_for_sync := {_, Policy}}) ->
    sync({Wait, Policy});
sync(#{waits := true}, #{wait_for_sync := Wait}, _) ->
    sync(Wait);
sync(#{waits := true}, _, #{wait_for_sync := {_, _} = Wait}) ->
    sync(Wait);
sync(_, _, _) ->
    {0, []}.

sync({Wait, Policy}) ->
    {Wait, [
        {~"X-Wait-Timeout", permitio_options:seconds(Wait)}
        | [{~"X-Timeout-Policy", atom_to_binary(Policy)} || Policy =/= default]
    ]}.

%% The JSON, and its text or `none`.
body(#{body := Body} = Request, Settings) ->
    Json =
        case Body of
            {Type, Name, Value} -> permitio_codec:to_json(Type, Value, Name);
            Make -> Make(Settings)
        end,
    Sent =
        case Request of
            #{field := Field} -> #{Field => Json};
            #{} -> Json
        end,
    {Sent, iolist_to_binary(permitio_json:encode(Sent))};
body(_, _) ->
    {null, none}.

check(#{check := Check}, Json) ->
    _ = Check(Json),
    ok;
check(_, _) ->
    ok.

%% A hidden value of a reply can be a key too, such as the email of a user.
args(Request, Mode) ->
    Given = permitio_hidden:reveal(maps:get(args, Request, #{})),
    #{
        Name => permitio_url:check(Name, Value, Mode)
     || Key := Value <- Given, Name <- [atom_to_binary(Key)]
    }.

options(#{options := {Table, Options}}) ->
    {Query, Wait} = permitio_options:query(Table, Options),
    {permitio_url:query(Query), Wait};
options(_) ->
    {~"", 0}.

token(#{token := Given}) ->
    Name = ~"elements_token",
    Text = permitio_codec:not_blank(permitio_codec:text(permitio_hidden:reveal(Given), Name), Name),
    permitio_config:is_credential(Text) orelse
        permitio_codec:refuse(
            Name, ~"has a space, a line break or another character that no token has"
        ),
    #{token => permitio_hidden:wrap(Text)};
token(_) ->
    #{}.

secrets(Request, Json) ->
    Marked =
        case Request of
            #{body := {Type, _, _}, field := Field} ->
                permitio_codec:secrets(Type, maps:get(Field, Json));
            #{body := {Type, _, _}} ->
                permitio_codec:secrets(Type, Json);
            #{} ->
                []
        end,
    More =
        case Request of
            #{secrets := Secrets} -> Secrets(Json);
            #{} -> []
        end,
    [permitio_hidden:wrap(Secret) || Secret <- Marked ++ More].

rule(#{resend := {Rule, {Field, Value, Other}}}, Json) ->
    case Json of
        #{Field := Value} -> Other;
        _ -> Rule
    end;
rule(#{resend := Rule}, _) ->
    Rule;
rule(#{method := Method}, _) when Method =:= post; Method =:= patch ->
    if_refused;
rule(_, _) ->
    if_failed.

%% The connection adds the credential.
headers(Verb, #{host := Host}, Body) ->
    Version = permitio_config:version(),
    Otp = list_to_binary(erlang:system_info(otp_release)),
    [
        {~"Host", Host},
        {~"Accept", ~"application/json"},
        {~"User-Agent", <<"permit-erlang/", Version/binary, " (OTP ", Otp/binary, ")">>},
        {~"X-Permit-SDK-Language", ~"erlang"},
        {~"X-Permit-SDK-Version", <<"erlang:", Version/binary>>}
        | content_headers(Verb, Body)
    ].

content_headers(Verb, none) when Verb =:= ~"GET"; Verb =:= ~"DELETE" ->
    [];
content_headers(_, none) ->
    [{~"Content-Length", ~"0"}];
content_headers(_, Body) ->
    [
        {~"Content-Type", ~"application/json"},
        {~"Content-Length", integer_to_binary(byte_size(Body))}
    ].

own_headers(#{headers := Headers}, Json) -> Headers(Json);
own_headers(_, _) -> [].

%% Adds the project and the environment if the path needs them and the caller did not name them.
scoped(Args, Path, Call) ->
    case permitio_url:names(Path) -- maps:keys(Args) of
        [] ->
            Args;
        Missing ->
            Scope = scope_of(Call),
            maps:merge(Args, #{Name => from_scope(Name, Scope) || Name <- Missing})
    end.

from_scope(~"proj_id", #{project := Project}) when is_binary(Project) -> Project;
from_scope(~"env_id", #{environment := Environment}) when is_binary(Environment) -> Environment;
from_scope(~"proj_id", _) -> no_scope(~"a project");
from_scope(~"env_id", _) -> no_scope(~"an environment").

-spec no_scope(binary()) -> no_return().
no_scope(What) ->
    permitio_codec:refuse(~"this call", [
        ~"needs ",
        What,
        ~", and neither the API key nor the scope of this client has one. ",
        ~"Use permitio:with_scope/3"
    ]).

scope_of(#{view := #{scope := Scope}}) ->
    Scope;
scope_of(#{settings := #{scope := #{} = Scope}}) ->
    Scope;
scope_of(#{client := Client, deadline := Deadline, context := Context}) ->
    #{operation := Operation} = Context,
    case permitio_client:scope(Client, Deadline) of
        {ok, Scope} ->
            Scope;
        {error, closed} ->
            throw({failed, closed(Operation)});
        {error, timeout} ->
            throw({failed, permitio_error:from_failure(Context, timeout)});
        {error, lost} ->
            Text = ~"the lookup of the scope of the API key ended without a result",
            throw({failed, permitio_error:new(unexpected_response, Operation, Text)});
        {error, #{} = Error} ->
            throw({failed, Error})
    end.

%% Attempts

attempt(Call, State) ->
    #{client := Client, server := Kind, deadline := Deadline, context := Context} = Call,
    case permitio_client:connection(Client, Kind, Deadline) of
        {ok, Connection} ->
            Begin = now_ms(),
            {Next, Answer} = permitio_http:request(Connection, map_get(request, Call), Deadline),
            _ = Next =:= keep andalso permitio_client:give_back(Client, Connection),
            answered(Answer, Begin, Call, State);
        {error, closed} ->
            {error, closed(map_get(operation, Context))};
        {error, timeout} ->
            {error, permitio_error:from_failure(Context, timeout)}
    end.

%% Nothing was sent, so this is not an attempt. A new connection is never gone, so this ends.
answered({error, gone}, _, Call, State) ->
    attempt(Call, State);
answered(Answer, Begin, Call, #{attempt := Attempt} = State) ->
    #{settings := Settings, report := Route, rule := Rule, deadline := Deadline} = Call,
    report(Settings, debug, Route#{
        status => shown_status(Answer), duration_ms => now_ms() - Begin, attempt => Attempt
    }),
    case Answer of
        {ok, #{status := Status} = Response} when Status < 300 ->
            read(Response, Call);
        _ ->
            case permitio_retry:next(Rule, Answer, State, Settings#{deadline => Deadline}) of
                {again, Wait, Next} ->
                    case pause(map_get(client, Call), Wait) of
                        ok -> attempt(Call, Next);
                        stopped -> failed({error, {sent, stopped}}, Call, State)
                    end;
                {late, Wait} ->
                    {error, Error} = failed(Answer, Call, State),
                    {late, Wait, Error};
                stop ->
                    failed(Answer, Call, State)
            end
    end.

%% Waits this long, or until the client ends.
pause(Client, Wait) ->
    Monitor = monitor(process, Client),
    receive
        {'DOWN', Monitor, process, _, _} -> stopped
    after Wait ->
        true = demonitor(Monitor, [flush]),
        ok
    end.

shown_status({ok, #{status := Status}}) -> Status;
shown_status({error, timeout}) -> timeout;
shown_status({error, {unreadable, _, _}}) -> unexpected_response;
shown_status({error, _}) -> connection.

failed({error, Failure}, #{context := Context}, _) ->
    {error, permitio_error:from_failure(Context, Failure)};
failed({ok, Response}, #{is_plain_delete := IsPlainDelete, context := Context}, State) ->
    #{unclear := Unclear} = State,
    %% An earlier attempt of this call may have deleted it.
    case IsPlainDelete andalso Unclear andalso permitio_error:is_gone(Response) of
        true -> ok;
        false -> {error, permitio_error:from_reply(Context, Response)}
    end.

%% Replies

read(_, #{reply := none}) ->
    ok;
read(#{status := Status, body := Text} = Response, #{reply := Reply, context := Context}) ->
    try
        case permitio_json:decode(Text) of
            {ok, Json} -> {ok, read_as(Reply, Json, Status)};
            {error, Reason} -> {error, permitio_error:unexpected(Context, Response, words(Reason))}
        end
    catch
        throw:{unexpected_response, Problem} ->
            {error, permitio_error:unexpected(Context, Response, Problem)}
    end.

read_as(Read, Json, Status) when is_function(Read) ->
    Read(Json, Status);
read_as({items, Field, Item}, Json, _) ->
    case Json of
        #{Field := Items} -> maps:get(items, read_page(Item, Items));
        _ -> permitio_codec:unexpected(Field, ~"is missing")
    end;
read_as(Type, Json, _) ->
    permitio_codec:from_json(Type, Json, ~"").

%% A list, or an object with the items and the counts.
read_page(Item, Items) when is_list(Items) ->
    #{items => read_items(Item, Items), total_count => null, page_count => null};
read_page(Item, #{~"data" := Items} = Page) when is_list(Items) ->
    #{
        items => read_items(Item, Items),
        total_count => count(~"total_count", Page),
        page_count => count(~"page_count", Page)
    };
read_page(_, _) ->
    permitio_codec:unexpected(~"", ~"is no page of a list").

read_items(Read, Items) when is_function(Read) ->
    [Read(Item) || Item <- Items];
read_items(Type, Items) ->
    permitio_codec:from_json({list, Type}, Items, ~"data").

count(Name, Page) ->
    case maps:get(Name, Page, null) of
        null -> null;
        Count when is_integer(Count), Count >= 0 -> Count;
        _ -> permitio_codec:unexpected(Name, ~"is no count")
    end.

words(cut_or_empty) -> ~"the body is empty or cut";
words(not_json) -> ~"the body is not valid JSON";
words(text_after_the_value) -> ~"the body has text after its JSON";
words(repeated_name) -> ~"an object has the same name twice";
words(too_deep) -> ~"the body is nested too deeply";
words(number_too_long) -> ~"the body has a number with too many digits".

now_ms() ->
    erlang:monotonic_time(millisecond).
