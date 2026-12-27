-module(permitio_json).
-moduledoc false.
%% Strict JSON. The decoder of OTP keeps one of two equal names in silence and has no limit for the
%% depth.

-export([decode/1, encode/1]).
-export_type([json/0, reason/0]).

-type json() :: null | boolean() | number() | binary() | [json()] | #{binary() => json()}.
-type reason() ::
    cut_or_empty
    | not_json
    | text_after_the_value
    | repeated_name
    | too_deep
    | number_too_long.

%% The codec sends free data with up to 200 levels, and a reply has some more around it.
-define(MAX_DEPTH, 220).
%% The time to read an integer grows with the square of its length.
-define(MAX_DIGITS, 1000).

%% The accumulator is the depth outside any list or object, and {Depth, Content} inside one.
-spec decode(binary()) -> {ok, json()} | {error, reason()}.
decode(Text) ->
    Decoders = #{
        array_start => fun(Outer) -> {deeper(Outer), []} end,
        array_push => fun(Value, {Depth, Items}) -> {Depth, [Value | Items]} end,
        array_finish => fun({_, Items}, Outer) -> {lists:reverse(Items), Outer} end,
        object_start => fun(Outer) -> {deeper(Outer), #{}} end,
        object_push => fun push_unique/3,
        object_finish => fun({_, Members}, Outer) -> {Members, Outer} end,
        integer => fun integer/1,
        %% Else a text that the caller keeps would keep the whole reply in memory.
        string => fun binary:copy/1
    },
    try json:decode(Text, 0, Decoders) of
        {Value, 0, <<>>} -> {ok, Value};
        {_, 0, _} -> {error, text_after_the_value}
    catch
        throw:{refused, Reason} -> {error, Reason};
        error:unexpected_end -> {error, cut_or_empty};
        %% The reason holds bytes of the reply, so none of it goes on.
        error:_ -> {error, not_json}
    end.

deeper({Depth, _}) -> deeper(Depth);
deeper(Depth) when Depth < ?MAX_DEPTH -> Depth + 1;
deeper(_) -> throw({refused, too_deep}).

push_unique(Name, _, {_, Members}) when is_map_key(Name, Members) ->
    throw({refused, repeated_name});
push_unique(Name, Value, {Depth, Members}) ->
    {Depth, Members#{Name => Value}}.

integer(<<$-, Digits/binary>>) -> -integer(Digits);
integer(Digits) when byte_size(Digits) > ?MAX_DIGITS -> throw({refused, number_too_long});
integer(Digits) -> binary_to_integer(Digits).

%% The codec has checked the value, so it holds only JSON types with binary names.
-spec encode(json()) -> iodata().
encode(Value) ->
    json:encode(Value).
