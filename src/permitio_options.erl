-module(permitio_options).
-moduledoc false.
%% Turns the map of options of a call into query parameters.

-export([query/2, seconds/1, nanoseconds/2, decimal/1]).
-export_type([option/0, kind/0]).

%% The name of the key, which is also the name of the parameter.
-type option() :: {atom(), kind()}.
-type kind() ::
    text
    %% A text that can be blank.
    | any_text
    %% One text or a list of them. The parameter is repeated.
    | texts
    | any_texts
    %% Sent only if it is true.
    | flag
    | boolean
    %% An integer from 1.
    | count
    %% The start and the end of a range of times, sent in whole seconds that include both.
    | time_from
    | time_to
    %% #{Name => Value}, sent as attr_Name.
    | attributes
    %% Milliseconds, sent in seconds and added to the time limit. The second one is not sent if 0.
    | wait
    | wait_not_zero
    %% Always sent, also if the caller does not give it.
    | {always, Parameter :: binary(), Default :: binary()}.

-define(LONGEST_WAIT, 60000).
-define(NANOSECONDS, 1_000_000_000).
%% Seconds from the year 0 to 1970, as `calendar` counts them.
-define(EPOCH, 62167219200).

%% The parameters in the order of the table, and the time that the API may wait.
%% Throws {invalid_argument, Text}.
-spec query([option()], term()) -> {[{binary(), binary()}], WaitMs :: non_neg_integer()}.
query(Table, Options) when is_map(Options) ->
    known([Name || {Name, _} <- Table], Options),
    Given = permitio_hidden:reveal(Options),
    Parameters = lists:flatmap(fun(Option) -> parameters(Option, Given) end, Table),
    Waits = [
        maps:get(Name, Given, 0)
     || {Name, Kind} <- Table, Kind =:= wait orelse Kind =:= wait_not_zero
    ],
    {Parameters, lists:sum(Waits)};
query(_, _) ->
    permitio_codec:refuse(~"the options", ~"must be a map").

known(Names, Options) ->
    case maps:keys(maps:without(Names, Options)) of
        [] ->
            ok;
        [Key | _] ->
            Problem =
                case [Name || Name <- Names, atom_to_binary(Name) =:= Key] of
                    [_] -> [~"need the atom ", Key, ~" as a key, not a text"];
                    [] -> [~"have no ", permitio_codec:key(Key)]
                end,
            permitio_codec:refuse(~"the options", Problem)
    end.

parameters({Name, Kind}, Given) ->
    case Given of
        #{Name := Value} -> given(Kind, Value, atom_to_binary(Name));
        #{} -> not_given(Kind)
    end.

not_given({always, Parameter, Default}) -> [{Parameter, Default}];
not_given(_) -> [].

%% A lookup that found nothing must not become a request for everything.
given(_, Unset, Name) when Unset =:= null; Unset =:= undefined; Unset =:= nil ->
    permitio_codec:refuse(Name, ~"is not set. Leave it out");
given({always, Parameter, _}, Value, Name) ->
    [{Parameter, permitio_codec:text(Value, Name)}];
given(attributes, Attributes, Name) ->
    attributes(Attributes, Name);
given(Kind, Value, Name) ->
    [{Name, Text} || Text <- values(Kind, Value, Name)].

values(Kind, [], Name) when Kind =:= texts; Kind =:= any_texts ->
    permitio_codec:refuse(Name, ~"is empty. Leave it out, or name at least one");
%% The guard is false for an improper list, which is refused as a text below.
values(texts, Values, Name) when length(Values) > 0 ->
    lists:flatmap(fun(Value) -> values(text, Value, Name) end, Values);
values(any_texts, Values, Name) when length(Values) > 0 ->
    lists:flatmap(fun(Value) -> values(any_text, Value, Name) end, Values);
values(Kind, Value, Name) when Kind =:= text; Kind =:= texts ->
    [permitio_codec:not_blank(permitio_codec:text(Value, Name), Name)];
values(Kind, Value, Name) when Kind =:= any_text; Kind =:= any_texts ->
    [permitio_codec:text(Value, Name)];
values(flag, false, _) ->
    [];
values(Kind, Value, _) when Kind =:= flag orelse Kind =:= boolean, is_boolean(Value) ->
    [atom_to_binary(Value)];
values(count, Value, _) when is_integer(Value), Value > 0 ->
    [integer_to_binary(Value)];
values(time_from, Value, Name) ->
    [at_least_one(floor_seconds(nanoseconds(Value, Name)))];
values(time_to, Value, Name) ->
    [at_least_one(-floor_seconds(-nanoseconds(Value, Name)))];
values(wait_not_zero, 0, _) ->
    [];
values(Kind, Value, _) when
    Kind =:= wait orelse Kind =:= wait_not_zero,
    is_integer(Value),
    Value >= 0,
    Value =< ?LONGEST_WAIT
->
    [seconds(Value)];
values(Kind, _, Name) ->
    permitio_codec:refuse(Name, [~"must be ", expected(Kind)]).

expected(Kind) when Kind =:= flag; Kind =:= boolean -> ~"true or false";
expected(count) -> ~"an integer from 1";
expected(_) -> ~"a number of milliseconds from 0 to 60000".

floor_seconds(Nanoseconds) when Nanoseconds >= 0 -> Nanoseconds div ?NANOSECONDS;
floor_seconds(Nanoseconds) -> (Nanoseconds + 1) div ?NANOSECONDS - 1.

%% The API ignores both times if one of them is 0.
at_least_one(Seconds) -> integer_to_binary(max(1, Seconds)).

%% A time as the API writes it, or integer seconds since 1970. Throws {invalid_argument, Text}.
-spec nanoseconds(term(), Name :: iodata()) -> integer().
nanoseconds(Seconds, _) when is_integer(Seconds) ->
    Seconds * ?NANOSECONDS;
nanoseconds(Time, Name) ->
    Text = permitio_codec:text(Time, Name),
    %% calendar:rfc3339_to_system_time/2 fails for a time that is not in the years 0 to 9999 of UTC.
    %% What it makes of a day or a zone that does not exist, and of a part of a second before 1970,
    %% depends on the version of OTP.
    Pattern =
        "^(\\d{4})-(\\d\\d)-(\\d\\d)[Tt ]([01]\\d|2[0-3]):([0-5]\\d):([0-5]\\d)(?:\\.(\\d{1,9}))?"
        "(?:[Zz]|([+-](?:[01]\\d|2[0-3]):[0-5]\\d))$",
    maybe
        {match, [Fraction, Zone | Parts]} ?=
            re:run(Text, Pattern, [dollar_endonly, {capture, [7, 8, 1, 2, 3, 4, 5, 6], binary}]),
        [Year, Month, Day, Hour, Minute, Second] = [binary_to_integer(Part) || Part <- Parts],
        Date = {Year, Month, Day},
        true ?= calendar:valid_date(Date),
        Local = calendar:datetime_to_gregorian_seconds({Date, {Hour, Minute, Second}}),
        (Local - ?EPOCH - offset(Zone)) * ?NANOSECONDS + fraction_of_a_second(Fraction)
    else
        _ -> permitio_codec:refuse(Name, ~"must be a time such as 2026-01-02T03:04:05Z, or seconds")
    end.

%% How many seconds the clock of a zone is ahead of UTC.
offset(<<>>) ->
    0;
offset(<<$-, Behind/binary>>) ->
    -offset(<<$+, Behind/binary>>);
offset(<<$+, Hours:2/binary, $:, Minutes:2/binary>>) ->
    (binary_to_integer(Hours) * 60 + binary_to_integer(Minutes)) * 60.

fraction_of_a_second(Digits) ->
    binary_to_integer(<<Digits/binary, (binary:copy(~"0", 9 - byte_size(Digits)))/binary>>).

%% The API compares the texts of the values. It writes a number as Python does.
attributes(Attributes, Path) when is_map(Attributes), map_size(Attributes) > 0 ->
    Named = [{permitio_codec:key(Key, Path), Value} || Key := Value <- Attributes],
    Sorted = lists:ukeysort(1, Named),
    length(Sorted) =:= length(Named) orelse
        permitio_codec:refuse(Path, ~"has one name as an atom and as a text"),
    [
        {<<"attr_", (permitio_codec:not_blank(Name, Path))/binary>>, attribute(Value, Path)}
     || {Name, Value} <- Sorted
    ];
attributes(_, Path) ->
    permitio_codec:refuse(Path, ~"must be a map with at least one attribute").

attribute(Value, _) when is_boolean(Value) -> atom_to_binary(Value);
attribute(Value, _) when is_integer(Value) -> integer_to_binary(Value);
attribute(Value, _) when is_float(Value) -> decimal(Value);
attribute(Value, Path) when is_binary(Value) -> permitio_codec:text(Value, Path);
attribute(_, Path) ->
    permitio_codec:refuse(Path, ~"has a value that is no text, number or boolean").

%% The shortest digits that give the same number again, without an exponent.
-spec decimal(float()) -> binary().
decimal(Value) when Value < 0 ->
    <<"-", (decimal(-Value))/binary>>;
decimal(Value) ->
    case binary:split(float_to_binary(abs(Value), [short]), ~"e") of
        [Text] ->
            Text;
        [<<First, $., Rest/binary>>, Exponent] ->
            Digits = <<First, (string:trim(Rest, trailing, "0"))/binary>>,
            shifted(Digits, binary_to_integer(Exponent))
    end.

%% The point stands after the first digit. A float with an exponent has no digit behind the point
%% that a positive exponent moves it to.
shifted(Digits, Exponent) when Exponent < 0 ->
    <<"0.", (binary:copy(~"0", -Exponent - 1))/binary, Digits/binary>>;
shifted(Digits, Exponent) ->
    Zeros = binary:copy(~"0", Exponent + 1 - byte_size(Digits)),
    <<Digits/binary, Zeros/binary, (fraction(Exponent))/binary>>.

%% The API writes 1e15 as 1000000000000000.0, and 1e16 without a fraction.
fraction(Exponent) when Exponent < 16 -> ~".0";
fraction(_) -> ~"".

%% 1500 is `1.5`, and 2000 is `2`.
-spec seconds(Milliseconds :: non_neg_integer()) -> binary().
seconds(Milliseconds) when Milliseconds rem 1000 =:= 0 ->
    integer_to_binary(Milliseconds div 1000);
seconds(Milliseconds) ->
    Fraction = io_lib:format("~3..0b", [Milliseconds rem 1000]),
    iolist_to_binary([
        integer_to_binary(Milliseconds div 1000), $., string:trim(Fraction, trailing, "0")
    ]).
