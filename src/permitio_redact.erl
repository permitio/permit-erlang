-module(permitio_redact).
-moduledoc false.
%% Cleans texts that come from a reply or from the system before a caller sees them. It finds a
%% secret as it is, as in JSON and as in a URL, and no copy that was changed in another way.

-export([cleaner/1, text/2, json/2, key/1, valid/1]).
-export_type([secret/0, secrets/0]).

%% Of `Bearer x`, the `x` alone is replaced too, but not if the text is `whole`.
-type secret() :: binary() | {whole, binary()}.
-type secrets() :: [permitio_hidden:hidden(secret())].

-define(MARK, ~"[REDACTED]").
-define(CUT, ~"...").
-define(SHORTEST_KEY, 8).
-define(MAX_LENGTH, 1024).
-define(MAX_JSON_LENGTH, 64000).
-define(MAX_JSON_DEPTH, 50).
%% Line breaks and all that moves the cursor or turns the direction of the text around.
-define(CONTROL,
    ~"[\\p{Cc}\\p{Zl}\\p{Zp}\\x{200e}\\x{200f}\\x{202a}-\\x{202e}\\x{2066}-\\x{2069}]+"
).
-define(PERMIT_KEY, ~"permit_key_[A-Za-z0-9_-]+").
%% The lookahead leaves the bracket of a mark to the last part, which replaces the mark.
-define(AUTHORIZATION, <<
    "(?i)(?:(authorization[\"']?\\s*[:=]\\s*[\\[\"']*(?!REDACTED]))",
    "(?:(?:bearer|basic|token|api-?key)\\s+)?",
    "|(\\bbearer\\s+)(?:(?:bearer|basic)\\s+)?)[^\\s\"',;]+"
>>).

%% The API key as a secret of a call. A shorter one is a placeholder, and to replace it would garble
%% other words.
-spec key(permitio_hidden:hidden(binary())) -> secrets().
key(Key) ->
    [Key || byte_size(Key()) >= ?SHORTEST_KEY].

%% Valid UTF-8 on one line, without the secrets, and at most 1024 characters long.
-spec text(binary(), secrets()) -> binary().
text(Text, Secrets) ->
    (cleaner(Secrets))(Text).

%% The same for several texts. A call can have thousands of secrets, and to prepare them takes far
%% longer than to clean a text.
-spec cleaner(secrets()) -> fun((binary()) -> binary()).
cleaner(Secrets) ->
    Forms = forms(Secrets),
    fun(Text) -> clean(Text, Forms) end.

%% The lines are joined first, which can make a secret whole that the server wrapped at a space. The
%% text is cut last, so that no part of a secret is left.
clean(Text, Forms) ->
    cut(string:trim(redact(one_line(valid(Text)), Forms))).

%% A character is a code point here, because there is no limit for the length of a grapheme.
cut(Text) ->
    case after_characters(Text, ?MAX_LENGTH) of
        ~"" ->
            Text;
        _ ->
            Rest = after_characters(Text, ?MAX_LENGTH - byte_size(?CUT)),
            Start = binary:part(Text, 0, byte_size(Text) - byte_size(Rest)),
            <<Start/binary, ?CUT/binary>>
    end.

after_characters(<<_/utf8, Rest/binary>>, Count) when Count > 0 ->
    after_characters(Rest, Count - 1);
after_characters(Rest, _) ->
    Rest.

%% With U+FFFD in place of each byte that is no UTF-8.
-spec valid(binary()) -> binary().
valid(Text) ->
    valid(Text, <<>>).

valid(<<Char/utf8, Rest/binary>>, Valid) -> valid(Rest, <<Valid/binary, Char/utf8>>);
valid(<<_, Rest/binary>>, Valid) -> valid(Rest, <<Valid/binary, 16#FFFD/utf8>>);
valid(<<>>, Valid) -> Valid.

one_line(Text) ->
    re:replace(Text, ?CONTROL, ~" ", [unicode, global, {return, binary}]).

%% Prepared for the search, which takes longer than the search in a short text.
forms(Secrets) ->
    Forms = [
        Form
     || Secret <- Secrets,
        Opened <- texts(Secret()),
        Shown <- [string:trim(one_line(Opened))],
        Shown =/= ~"",
        Form <- [Shown, in_json(Opened), uri_string:quote(Opened)]
    ],
    case lists:usort(Forms) of
        [] -> none;
        Different -> binary:compile_pattern(Different)
    end.

%% The server can repeat only the `x` of `Bearer x`.
texts({whole, Text}) -> [Text];
texts(Text) -> [Text | after_scheme(Text)].

after_scheme(Secret) ->
    Pattern = ~"(?is)^\\s*(?:bearer|basic|token)\\s(.*)",
    case re:run(Secret, Pattern, [unicode, {capture, all_but_first, binary}]) of
        {match, [Rest]} -> [string:trim(Rest)];
        nomatch -> []
    end.

in_json(Text) ->
    Quoted = iolist_to_binary(permitio_json:encode(Text)),
    binary:part(Quoted, 1, byte_size(Quoted) - 2).

%% Of two forms that start at the same place in a text, `binary` takes the longer one.
redact(Text, Forms) ->
    Known =
        case Forms of
            none -> Text;
            _ -> binary:replace(Text, Forms, ?MARK, [global])
        end,
    NoKey = re:replace(Known, ?PERMIT_KEY, ?MARK, [global, {return, binary}]),
    Marked = <<"\\1\\2", ?MARK/binary>>,
    re:replace(NoKey, ?AUTHORIZATION, Marked, [unicode, global, {return, binary}]).

%% The same for every text, name and number of a value. The last items and members of a value that
%% is too long are left out, and a list or map that is too deep is `...`.
-spec json(permitio_json:json(), secrets()) -> permitio_json:json().
json(Value, Secrets) ->
    {Copy, _} = copy(Value, forms(Secrets), 1, ?MAX_JSON_LENGTH),
    Copy.

%% Returns the copy and how many characters are left.
copy(Value, _, _, Left) when is_boolean(Value); Value =:= null ->
    {Value, Left - 2};
copy(Value, Forms, _, Left) when is_number(Value) ->
    [Digits | _] = Texts = digits(Value),
    Copy =
        case Forms =/= none andalso binary:match(iolist_to_binary(Texts), Forms) =/= nomatch of
            true -> ?MARK;
            false -> Value
        end,
    {Copy, Left - byte_size(Digits) - 2};
copy(Value, Forms, _, Left) when is_binary(Value) ->
    Copy = clean(Value, Forms),
    {Copy, Left - byte_size(Copy) - 2};
copy(_, _, Depth, Left) when Depth > ?MAX_JSON_DEPTH ->
    {?CUT, Left - 2};
copy(Value, Forms, Depth, Left) when is_list(Value) ->
    items(Value, Forms, Depth, {[], Left - 2});
copy(Value, Forms, Depth, Left) ->
    members(maps:next(maps:iterator(Value, ordered)), Forms, Depth, {#{}, Left - 2}).

%% A number in all its texts.
digits(Value) when is_integer(Value) ->
    [integer_to_binary(Value)];
digits(Value) ->
    [float_to_binary(Value, [short]), ~" ", permitio_options:decimal(Value)].

%% An item is there as a whole or not at all.
items([Item | Rest], Forms, Depth, {Copies, Left}) ->
    case copy(Item, Forms, Depth + 1, Left) of
        {_, Over} when Over < 0 -> {lists:reverse(Copies), Over};
        {Copy, Room} -> items(Rest, Forms, Depth, {[Copy | Copies], Room})
    end;
items([], _, _, {Copies, Left}) ->
    {lists:reverse(Copies), Left}.

members({Name, Value, Next}, Forms, Depth, {Copies, Left}) when Left >= 0 ->
    {Key, Room} = copy(Name, Forms, Depth, Left),
    {Copy, Rest} =
        case re:run(Name, ~"(?i)authorization[^\\p{L}\\p{N}]*$", [unicode, {capture, none}]) of
            match -> {?MARK, Room};
            nomatch -> copy(Value, Forms, Depth + 1, Room)
        end,
    members(maps:next(Next), Forms, Depth, {Copies#{Key => Copy}, Rest});
members(_, _, _, Result) ->
    Result.
