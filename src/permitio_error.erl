-module(permitio_error).
-moduledoc false.
%% Builds every error map. No text in it holds a credential.

-export([new/3, from_reply/2, from_failure/2, unexpected/3, is_gone/1]).
-export_type([context/0, failure/0, private_reply/0]).

%% What an error says about the call.
-type context() :: #{
    operation := binary(),
    server := permitio_config:server(),
    %% The time limit of the call in milliseconds.
    limit := pos_integer(),
    secrets := permitio_redact:secrets(),
    container_only := boolean(),
    private_reply => private_reply()
}.
%% The texts of a reply with this status can have personal data that the caller did not send. The
%% hint stands in the message in their place.
-type private_reply() :: {Status :: 400..599, Hint :: binary()}.
%% Why there is no reply that can be used. The atoms are those of permitio_http and of the sockets.
-type failure() ::
    timeout
    | {not_sent | sent, atom()}
    | {unreadable, atom(), 100..999 | none}.
%% What the body of an error says, as the server wrote it.
-type body() :: #{
    id := binary() | none,
    title := binary() | none,
    code := binary() | none,
    message := binary() | none,
    fields := [#{location := binary(), message := binary(), type := binary() | none}],
    additional_info := permitio_json:json()
}.

-define(MAX_LISTED_FIELDS, 10).
%% So that a long list costs no more time than the rest of a call.
-define(MAX_FIELDS, 1000).
-define(NOTHING, #{
    id => none, title => none, code => none, message => none, fields => [], additional_info => null
}).
%% What the API answers for a path without a route, and also for some objects.
-define(UNKNOWN_PATH, ?NOTHING#{message := ~"Not Found"}).

%% The text is one of the SDK, which names no value.
-spec new(permitio:error_kind(), Operation :: binary(), Text :: iodata()) -> permitio:error().
new(Kind, Operation, Text) ->
    #{
        kind => Kind,
        operation => Operation,
        message => iolist_to_binary([Operation, ~": ", Text])
    }.

%% A reply whose status is not from 200 to 299.
-spec from_reply(context(), permitio_http:response()) -> permitio:error().
from_reply(Context, #{status := Status} = Response) when Status < 400 ->
    Text = [
        ~"status ", integer_to_binary(Status), ~", a redirect, which the client does not follow"
    ],
    unexpected_response(Context, Response, Text);
from_reply(Context, #{status := Status, headers := Headers, body := Text}) ->
    #{operation := Operation, secrets := Secrets} = Context,
    #{id := Id, code := Code, fields := Failed, additional_info := Info} = Body = body(Text),
    Clean = permitio_redact:cleaner(Secrets),
    Fields = [clean_field(Field, Clean) || Field <- lists:sublist(Failed, ?MAX_FIELDS)],
    Said = given(#{
        code => cleaned(Code, Clean),
        detail => detail(Body, Fields, Clean),
        request_id => request_id(Id, Headers, Clean),
        additional_info => permitio_redact:json(Info, Secrets),
        retry_after => retry_after(Status, Headers)
    }),
    IsPrivate = is_private(Context, Status),
    Message = [
        ~"status ",
        integer_to_binary(Status),
        [[$\s, Shown] || #{code := Shown} <- [Said]],
        [[~": ", Detail] || #{detail := Detail} <- [Said], not IsPrivate],
        [[~" (request ", Shown, $)] || #{request_id := Shown} <- [Said]],
        [[~". ", Hint] || Hint <- hint(Context, Status, Text, Body)]
    ],
    Texts = maps:merge(Said, #{fields => Fields || Fields =/= []}),
    Shown =
        case IsPrivate of
            true -> maps:map(fun hide/2, Texts);
            false -> Texts
        end,
    maps:merge(new(kind(Status), Operation, Message), Shown#{status => Status}).

is_private(#{private_reply := {Status, _}}, Status) -> true;
is_private(_, _) -> false.

hide(Key, Value) when Key =:= detail; Key =:= fields; Key =:= additional_info ->
    permitio_hidden:wrap(Value);
hide(_, Value) ->
    Value.

%% A reply with a status from 200 to 299 whose content the SDK cannot use. The text says why. It can
%% name a field of the reply.
-spec unexpected(context(), permitio_http:response(), Why :: iodata()) -> permitio:error().
unexpected(#{secrets := Secrets} = Context, #{status := Status} = Response, Why) ->
    Words = permitio_redact:text(iolist_to_binary(Why), Secrets),
    unexpected_response(Context, Response, unexpected_reply(Context, Status, Words)).

unexpected_response(Context, #{status := Status, headers := Headers}, Text) ->
    #{operation := Operation, secrets := Secrets} = Context,
    Error = new(unexpected_response, Operation, Text),
    Id = request_id(none, Headers, permitio_redact:cleaner(Secrets)),
    maps:merge(Error#{status => Status}, given(#{request_id => Id})).

%% A call that ended without a reply that can be used.
-spec from_failure(context(), failure()) -> permitio:error().
from_failure(#{operation := Operation, limit := Limit} = Context, timeout) ->
    new(timeout, Operation, [
        ~"no complete reply from ",
        server(Context),
        ~" within ",
        integer_to_binary(Limit),
        ~" ms. ",
        what_to_check(Context)
    ]);
from_failure(#{operation := Operation} = Context, {unreadable, Why, none}) ->
    new(unexpected_response, Operation, unexpected_reply(Context, none, reason(Why)));
from_failure(#{operation := Operation} = Context, {unreadable, Why, Status}) ->
    Error = new(unexpected_response, Operation, unexpected_reply(Context, Status, reason(Why))),
    Error#{status => Status};
from_failure(#{operation := Operation}, {_, stopped}) ->
    new(closed, Operation, ~"the client was stopped before the call ended");
from_failure(#{operation := Operation} = Context, {_, proxy_wants_a_login}) ->
    new(connection, Operation, [
        ~"no reply from ",
        server(Context),
        ~" (the proxy asked for a user name and a password, which this client cannot send). ",
        ~"Use a proxy without a login"
    ]);
from_failure(#{operation := Operation} = Context, {_, Reason}) ->
    new(connection, Operation, [
        ~"no reply from ",
        server(Context),
        ~" (",
        reason(Reason),
        ~"). ",
        what_to_check(Context)
    ]).

unexpected_reply(Context, Status, Words) ->
    Start = [[~"with status ", integer_to_binary(Status), $\s] || Status =/= none],
    [~"unexpected reply ", Start, ~"from ", server(Context), ~": ", Words].

server(#{server := #{kind := Kind, url := Url}, secrets := Secrets}) ->
    Name =
        case Kind of
            api -> ~"the Permit API at ";
            pdp -> ~"the PDP at "
        end,
    [Name, permitio_redact:text(Url, Secrets)].

what_to_check(#{server := #{kind := api}}) ->
    ~"Check the API URL, and that this machine can reach it";
what_to_check(#{server := #{is_cloud := true}}) ->
    ~"Check that this machine can reach it";
what_to_check(#{server := #{is_loopback := IsLoopback}}) ->
    [
        ~"Check that the PDP is running, and that the PDP URL is right",
        [
            ~". Inside a container, localhost is that container and not its host"
         || IsLoopback
        ]
    ].

%% The atoms of `ssl` differ between versions of OTP. These words are for a person.
reason(nxdomain) ->
    ~"host not found";
reason(closed) ->
    ~"connection closed";
reason(Alert) when Alert =:= bad_certificate; Alert =:= handshake_failure; Alert =:= tls_failed ->
    [
        ~"the TLS handshake failed. ",
        ~"The certificate of the server may be for another host name"
    ];
reason(unknown_ca) ->
    ~"the certificate of the server is not from an authority that this system knows";
reason(certificate_expired) ->
    ~"the certificate of the server has expired";
reason(proxy_refused) ->
    ~"the proxy refused the connection";
reason(too_long) ->
    ~"the body is longer than 64 MiB";
reason(no_clear_length) ->
    ~"it does not say how long its body is";
reason(not_http) ->
    ~"it is not HTTP/1.1";
reason(bad_chunk) ->
    ~"a chunk of its body is broken";
reason(headers_too_long) ->
    ~"its headers are too long";
reason(bad_status) ->
    ~"its status is no HTTP status";
reason(Reason) ->
    case inet:format_error(Reason) of
        "unknown POSIX error" ++ _ -> string:replace(atom_to_binary(Reason), ~"_", ~" ", all);
        Words -> Words
    end.

kind(401) -> unauthorized;
kind(403) -> forbidden;
kind(404) -> not_found;
kind(409) -> conflict;
kind(422) -> validation;
kind(429) -> rate_limited;
kind(Status) when Status >= 500, Status < 600 -> server;
kind(_) -> api.

%% Drops what the reply does not say.
given(Said) ->
    maps:filter(fun(_, Value) -> Value =/= none andalso Value =/= null end, Said).

cleaned(none, _) ->
    none;
cleaned(Text, Clean) ->
    case Clean(Text) of
        ~"" -> none;
        Cleaned -> Cleaned
    end.

clean_field(#{location := Location, message := Message, type := Type}, Clean) ->
    given(#{
        location => Clean(Location),
        message => Clean(Message),
        type => cleaned(Type, Clean)
    }).

detail(#{message := Message, title := Title, fields := Failed}, Fields, Clean) ->
    More = length(Failed) - ?MAX_LISTED_FIELDS,
    case {cleaned(Message, Clean), Fields} of
        {none, []} -> cleaned(Title, Clean);
        {Start, []} -> Start;
        {none, _} -> cleaned(summary(Fields, More), Clean);
        {Start, _} -> cleaned(<<Start/binary, $\s, (summary(Fields, More))/binary>>, Clean)
    end.

summary(Fields, More) ->
    Listed = [
        [[[Location, ~": "] || Location =/= ~""], Message]
     || #{location := Location, message := Message} <- lists:sublist(Fields, ?MAX_LISTED_FIELDS)
    ],
    iolist_to_binary([
        lists:join(~"; ", Listed),
        [[~"; and ", integer_to_binary(More), ~" more"] || More > 0]
    ]).

request_id(Id, Headers, Clean) ->
    case cleaned(Id, Clean) of
        none -> cleaned(maps:get(~"x-request-id", Headers, none), Clean);
        Cleaned -> Cleaned
    end.

retry_after(429, #{~"retry-after" := Header}) ->
    permitio_retry:retry_after(Header, erlang:system_time(second));
retry_after(_, _) ->
    none.

%% One text or none.
hint(#{private_reply := {Status, Hint}}, Status, _, _) ->
    [Hint];
hint(#{server := #{kind := api}}, 404, _, Body) when Body =:= ?UNKNOWN_PATH ->
    [~"If the object exists, check the API URL: the API answers an unknown path like this too"];
hint(#{server := #{kind := api}}, _, _, _) ->
    [];
hint(#{server := #{is_cloud := IsCloud}}, Status, _, _) when Status =:= 401; Status =:= 403 ->
    case IsCloud of
        true -> [~"Check the API key"];
        false -> [~"Check that the PDP runs with the same API key as this client"]
    end;
hint(_, 424, _, _) ->
    [~"Permit made the change, and it did not reach the PDP within the wait"];
hint(#{container_only := true, operation := Operation}, 404, Text, _) ->
    %% The cloud PDP gives no body for a route that it does not serve. With a body, the object does
    %% not exist.
    case re:run(Text, ~"\\S", [{capture, none}]) of
        nomatch -> [container_only(Operation)];
        match -> []
    end;
hint(#{container_only := true, operation := Operation}, Status, _, _) when
    Status =:= 405; Status =:= 501
->
    [container_only(Operation)];
hint(_, _, _, _) ->
    [].

container_only(Operation) ->
    [
        ~"Only the PDP container serves this call. The cloud PDP does not",
        [
            [
                ~". There, permitio:get_user_permissions/2 returns the user's permissions in ",
                ~"every tenant"
            ]
         || Operation =:= ~"check_in_all_tenants"
        ]
    ].

%% Whether a 404 is the API's own answer for an object that is not there. A gateway, or a server
%% without this path, can answer 404 too.
-spec is_gone(permitio_http:response()) -> boolean().
is_gone(#{status := 404, body := Text}) ->
    case body(Text) of
        #{code := none, message := <<"No such user found under tenant ", _/binary>>} -> true;
        #{code := Code} -> Code =:= ~"NOT_FOUND"
    end;
is_gone(_) ->
    false.

%% A body that is no JSON object, such as an HTML page of a proxy, says nothing. So does a known
%% field of another type. A byte that is no UTF-8 and an escaped half of a surrogate pair are
%% replaced, so that they do not lose the rest.
-spec body(binary()) -> body().
body(Text) ->
    case permitio_json:decode(whole_pairs(permitio_redact:valid(Text), <<>>)) of
        {ok, #{} = Json} ->
            {Detail, Failed} = inner(maps:get(~"detail", Json, null)),
            Info = maps:get(~"additional_info", Json, null),
            #{
                id => text([~"id"], Json),
                title => text([~"title"], Json),
                code => text([~"error_code"], Json),
                message => first([text([~"message"], Json), Detail]),
                fields => reports(Info, Failed),
                additional_info => Info
            };
        _ ->
            ?NOTHING
    end.

whole_pairs(<<"\\u", Code:4/binary, Rest/binary>>, Done) ->
    case {half(Code), Rest} of
        {none, _} ->
            whole_pairs(Rest, <<Done/binary, "\\u", Code/binary>>);
        {first, <<"\\u", Next:4/binary, After/binary>>} ->
            case half(Next) of
                second ->
                    whole_pairs(After, <<Done/binary, "\\u", Code/binary, "\\u", Next/binary>>);
                _ ->
                    whole_pairs(Rest, <<Done/binary, "\\ufffd">>)
            end;
        _ ->
            whole_pairs(Rest, <<Done/binary, "\\ufffd">>)
    end;
whole_pairs(<<$\\, Escaped, Rest/binary>>, Done) ->
    whole_pairs(Rest, <<Done/binary, $\\, Escaped>>);
whole_pairs(<<Byte, Rest/binary>>, Done) ->
    whole_pairs(Rest, <<Done/binary, Byte>>);
whole_pairs(<<>>, Done) ->
    Done.

half(<<D, Digit, _, _>>) when D =:= $d; D =:= $D ->
    case {lists:member(Digit, "89abAB"), lists:member(Digit, "cdefCDEF")} of
        {true, _} -> first;
        {_, true} -> second;
        _ -> none
    end;
half(_) ->
    none.

%% The API lists what is wrong with a set of conditions in the additional info.
reports(#{} = Info, Failed) ->
    case inner(Info) of
        {_, []} -> Failed;
        {_, Reports} -> Reports
    end;
reports(_, Failed) ->
    Failed.

%% The text and the fields of a detail, which is a text, a list of fields or an object with them.
%% Another name in it, such as `token`, can hold what the caller sent, so it is not read.
inner(Detail) when is_binary(Detail) ->
    {Detail, []};
inner(Detail) when is_list(Detail) ->
    {none, fields(Detail)};
inner(#{} = Detail) ->
    Names = [~"error", ~"errors", ~"reports"],
    {
        text(Names, Detail),
        lists:flatmap(fun(Name) -> named(maps:get(Name, Detail, null)) end, Names)
    };
inner(_) ->
    {none, []}.

named(Values) when is_list(Values) ->
    fields(Values);
named(#{} = Values) ->
    fields([Value || <<"error-", _/binary>> := Value <- maps:iterator(Values, ordered)]);
named(_) ->
    [].

%% `input` repeats what the caller sent, so it is not read.
fields(Values) ->
    [
        #{location => location(Value), message => Message, type => text([~"type", ~"code"], Value)}
     || #{} = Value <- Values,
        Message <- [text([~"msg", ~"message"], Value)],
        Message =/= none
    ].

location(#{~"reference" := Reference}) when is_binary(Reference) ->
    Reference;
location(Value) ->
    Parts = maps:get(~"loc", Value, maps:get(~"location", Value, null)),
    case is_list(Parts) of
        true -> iolist_to_binary(lists:join($., lists:flatmap(fun part/1, Parts)));
        false -> ~""
    end.

part(Part) when is_integer(Part) -> [integer_to_binary(Part)];
part(Part) when is_binary(Part) -> [Part];
part(_) -> [].

%% The first of these names that has a text.
text(Names, Json) ->
    first([Text || Name <- Names, #{Name := Text} <- [Json], is_binary(Text)]).

first([none | Rest]) -> first(Rest);
first([Text | _]) -> Text;
first([]) -> none.
