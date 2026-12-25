-module(permitio_url).
-moduledoc false.
%% The only place that builds a path or a query.

-export([path/3, check/3, names/1, query/1]).
-export_type([mode/0]).

%% Strict also refuses what the PDP or a proxy in front of it may rewrite.
-type mode() :: lenient | strict.

%% The control characters from U+0080 to U+009F are two bytes in UTF-8.
-define(SLASH_OR_CONTROL, "/|[\\x00-\\x1f\\x7f]|\\xc2[\\x80-\\x9f]").

%% A name in braces is a segment that an argument fills. Throws {invalid_argument, Text}.
-spec path(Template :: binary(), #{binary() => term()}, mode()) -> binary().
path(Template, Arguments, Mode) ->
    [<<>> | Segments] = binary:split(Template, ~"/", [global]),
    iolist_to_binary([[$/, segment(Segment, Arguments, Mode)] || Segment <- Segments]).

segment(Segment, Arguments, Mode) ->
    case names(Segment) of
        [Name] -> quote(check(Name, maps:get(Name, Arguments), Mode));
        [] -> Segment
    end.

%% The names of the arguments that a path needs.
-spec names(Template :: binary()) -> [binary()].
names(Template) ->
    case re:run(Template, ~"{([a-z_]+)}", [global, {capture, all_but_first, binary}]) of
        {match, Found} -> lists:append(Found);
        nomatch -> []
    end.

%% The message has the name and never the value. Throws {invalid_argument, Text}.
-spec check(Name :: iodata(), term(), mode()) -> binary().
check(Name, Value, Mode) ->
    Text = permitio_codec:not_blank(permitio_codec:text(Value, Name), Name),
    Parts = binary:split(Text, [~"/", ~"\\"], [global]),
    lists:any(fun(Part) -> Part =:= ~"." orelse Part =:= ~".." end, Parts) andalso
        permitio_codec:refuse(Name, ~"has a part that is . or .."),
    {Pattern, Problem} = refused(Mode),
    re:run(Text, Pattern, [{capture, none}]) =:= nomatch orelse
        permitio_codec:refuse(Name, Problem),
    Text.

refused(lenient) ->
    {<<?SLASH_OR_CONTROL>>, ~"has a slash or a control character"};
refused(strict) ->
    {<<?SLASH_OR_CONTROL, "|[\\\\?#]|%[0-9A-Fa-f]{2}|;\\z">>, [
        ~"has a slash, a control character, one of \\ ? #, an escape such as %2F, or a ",
        ~"semicolon at its end"
    ]}.

%% The parameters in their order, with the question mark. The texts are valid UTF-8.
-spec query([{Name :: binary(), Value :: binary()}]) -> binary().
query([]) ->
    ~"";
query(Parameters) ->
    Pairs = [[quote(Name), $=, quote(Value)] || {Name, Value} <- Parameters],
    iolist_to_binary([$?, lists:join($&, Pairs)]).

%% Escapes every byte but A-Z, a-z, 0-9, `-`, `.`, `_` and `~`.
quote(Text) ->
    uri_string:quote(Text).
