-module(permitio_codec).
-moduledoc false.
%% Reads and writes models with the tables of permitio_model_specs. The texts of its errors name
%% fields. They never hold a value, nor a name of the caller's own maps.

-export([to_json/3, free/2, from_json/3, secrets/2]).
-export([text/2, is_blank/1, not_blank/2, key/1, key/2, known/3]).
-export([at/2, at_index/2, refuse/2, unexpected/2]).

%% permitio_json reads some more, because a request or a reply has levels around the free data.
-define(MAX_LEVELS, 200).

%%% Requests

%% Checks what the caller gave. Name is the argument, for the message.
%% Throws {invalid_argument, Text}.
-spec to_json(permitio_model_specs:type(), term(), Name :: binary()) -> permitio_json:json().
to_json(Type, Value, Name) ->
    write(Type, permitio_hidden:reveal(Value), Name).

%% As `any` of to_json/3, with numbers of every size: the context of a check is not stored.
-spec free(term(), Name :: iodata()) -> permitio_json:json().
free(Value, Name) ->
    free(permitio_hidden:reveal(Value), Name, {1, any_size}).

write({model, Model}, Value, Path) ->
    {_, Fields} = permitio_model_specs:model(Model),
    known([Key || {Key, _, _, _} <- Fields], Value, Path),
    maps:from_list(lists:flatmap(fun(Field) -> write_field(Field, Value, Path) end, Fields));
%% The guard is false for an improper list, and is_list/1 is not.
write({list, Type}, Value, Path) when length(Value) >= 0 ->
    [write(Type, Item, at_index(Path, Index)) || {Index, Item} <- lists:enumerate(0, Value)];
write({map, any}, Value, Path) when is_map(Value) ->
    write(any, Value, Path);
write({map, Type}, Value, Path) when is_map(Value) ->
    named(fun(Item) -> write(Type, Item, Path) end, Value, Path);
write(any, Value, Path) ->
    free(Value, Path, {1, stored});
write(boolean, Value, _) when is_boolean(Value) ->
    Value;
write(integer, Value, _) when is_integer(Value) ->
    Value;
write(number, Value, _) when is_number(Value) ->
    Value;
write(texts, Value, Path) ->
    write({list, string}, Value, Path);
write(secret_texts, Value, Path) when is_map(Value) ->
    write({map, string}, Value, Path);
write(Type, Value, Path) when Type =:= string; Type =:= date_time; Type =:= secret_texts ->
    text(Value, Path);
write(Type, _, Path) ->
    refuse(Path, [~"must be ", expected(Type)]).

write_field({Key, Name, Type, Flags}, Model, Path) ->
    case Model of
        #{Key := null} ->
            null_is_sent(Flags) orelse
                refuse(at(Path, Key), [~"cannot be null here. ", advice(Flags)]),
            [{Name, null}];
        #{Key := Unset} when Unset =:= undefined; Unset =:= nil ->
            refuse(at(Path, Key), [~"is ", key(Unset), ~". ", advice(Flags)]);
        #{Key := Value} ->
            Json = write(Type, Value, at(Path, Key)),
            lists:member(not_blank, Flags) andalso is_blank(Json) andalso
                refuse(at(Path, Key), ~"is blank. Give its key or ID"),
            [{Name, Json}];
        #{} ->
            case need(Flags) of
                optional -> [{Name, Default} || {always, Default} <- Flags];
                null_if_missing -> [{Name, null}];
                value_or_null -> refuse(Path, [needs(Key), ~": a value, or null to clear it"]);
                value -> refuse(Path, needs(Key))
            end
    end.

%% Null clears a field in some updates. Some requests need a field that has no value yet, and the
%% API takes null there.
need(Flags) ->
    case [Flag || Flag <- [required, nullable, clears], lists:member(Flag, Flags)] of
        [required, nullable, clears] -> value_or_null;
        [required, nullable] -> null_if_missing;
        [required | _] -> value;
        _ -> optional
    end.

null_is_sent(Flags) ->
    lists:member(clears, Flags) orelse need(Flags) =:= null_if_missing.

advice(Flags) ->
    case {need(Flags), lists:member(clears, Flags)} of
        {value, _} -> ~"It needs a value";
        {value_or_null, _} -> ~"Give a value, or null to clear it";
        {_, true} -> ~"Leave the field out, or use null to clear it";
        {_, false} -> ~"Leave the field out"
    end.

needs(Key) ->
    [~"needs the field ", key(Key)].

free(Value, Path, {Level, _}) when Level > ?MAX_LEVELS, is_list(Value) orelse is_map(Value) ->
    refuse(Path, [~"has more than ", integer_to_binary(?MAX_LEVELS), ~" levels of lists and maps"]);
free(Value, _, _) when is_boolean(Value); Value =:= null ->
    Value;
%% The API stores the integers of 64 bits, signed or unsigned. JSON has the float -2^63 with fewer
%% digits, as -9.223372036854776e18, and that is less than -2^63.
free(Value, Path, {_, stored}) when
    is_number(Value), Value < -(1 bsl 63);
    is_float(Value), Value =< -(1 bsl 63);
    is_number(Value), Value >= 1 bsl 64
->
    refuse(Path, ~"has a number that does not fit into 64 bits. Send it as text");
free(Value, _, _) when is_number(Value) ->
    Value;
free(Value, Path, _) when is_binary(Value) ->
    text(Value, Path);
free(Value, Path, {Level, Size}) when length(Value) >= 0 ->
    [free(Item, Path, {Level + 1, Size}) || Item <- Value];
free(Value, Path, {Level, Size}) when is_map(Value) ->
    named(fun(Item) -> free(Item, Path, {Level + 1, Size}) end, Value, Path);
free(_, Path, _) ->
    refuse(Path, [
        ~"has a value that JSON does not have. ",
        ~"Use text as a binary, a number, a boolean, null, a list or a map"
    ]).

%% The names can be atoms or texts, and one name cannot be there as both.
named(Write, Value, Path) ->
    Named = #{key(Key, Path) => Write(Item) || Key := Item <- Value},
    map_size(Named) =:= map_size(Value) orelse
        refuse(Path, ~"has one name as an atom and as a text"),
    Named.

%% The name of a member that the caller gave as an atom or as a text.
-spec key(term(), Path :: iodata()) -> binary().
key(Key, _) when is_atom(Key) -> atom_to_binary(Key);
key(Key, Path) when is_binary(Key) -> text(Key, Path);
key(_, Path) -> refuse(Path, ~"has a name that is neither an atom nor a text").

%% A key for a message. What is not an atom could be anything.
-spec key(term()) -> binary().
key(Key) when is_atom(Key) -> atom_to_binary(Key);
key(_) -> ~"key that is not an atom".

%% Refuses a value that is not a map, and a key that is not one of these atoms.
-spec known([atom()], term(), Path :: iodata()) -> ok.
known(Keys, Value, Path) when is_map(Value) ->
    case maps:keys(maps:without(Keys, Value)) of
        [] ->
            ok;
        [Key | _] when is_atom(Key) ->
            refuse(Path, [~"has no field ", key(Key)]);
        [Key | _] ->
            case [Known || Known <- Keys, atom_to_binary(Known) =:= Key] of
                [Known] -> refuse(Path, [~"needs the atom ", key(Known), ~" as a key, not a text"]);
                [] -> refuse(Path, ~"has a key that is not an atom")
            end
    end;
known(_, _, Path) ->
    refuse(Path, ~"must be a map").

%% A text of the caller, as a binary. A string or an atom is refused.
-spec text(term(), Path :: iodata()) -> binary().
text(Value, Path) when is_binary(Value) ->
    case unicode:characters_to_binary(Value) of
        Value -> Value;
        _ -> refuse(Path, ~"is not valid UTF-8")
    end;
text(_, Path) ->
    refuse(Path, ~"must be text as a binary, such as ~\"alice\"").

-spec not_blank(binary(), Path :: iodata()) -> binary().
not_blank(Text, Path) ->
    not is_blank(Text) orelse refuse(Path, ~"is blank"),
    Text.

%% string:trim/1 leaves some spaces of Unicode, such as the one that does not break.
-spec is_blank(binary()) -> boolean().
is_blank(<<Char/utf8, Rest/binary>>) -> is_space(Char) andalso is_blank(Rest);
is_blank(Rest) -> Rest =:= <<>>.

is_space(Char) when Char >= 9, Char =< 13 -> true;
is_space(Char) when Char >= 16#1C, Char =< 16#20 -> true;
is_space(Char) when Char >= 16#2000, Char =< 16#200A -> true;
is_space(Char) ->
    lists:member(Char, [16#85, 16#A0, 16#1680, 16#2028, 16#2029, 16#202F, 16#205F, 16#3000]).

%%% Replies

%% Reads what the API sent. Path is the place in the reply, for the message, and empty for the
%% whole reply. Throws {unexpected_response, Text}.
-spec from_json(permitio_model_specs:type(), permitio_json:json(), Path :: binary()) -> term().
from_json(Type, Value, Path) ->
    read(Type, Value, Path).

read({model, Model}, Value, Path) when is_map(Value) ->
    {Direction, Fields} = permitio_model_specs:model(Model),
    Read = fun(Field) -> read_field(Field, Direction, Value, Path) end,
    maps:from_list(lists:flatmap(Read, Fields));
read({list, Type}, Value, Path) when is_list(Value) ->
    [read(Type, Item, at_index(Path, Index)) || {Index, Item} <- lists:enumerate(0, Value)];
read({map, Type}, Value, Path) when is_map(Value) ->
    #{Name => read(Type, Item, Path) || Name := Item <- Value};
read(any, Value, _) ->
    Value;
read(boolean, Value, _) when is_boolean(Value) ->
    Value;
read(integer, Value, _) when is_integer(Value) ->
    Value;
read(number, Value, _) when is_number(Value) ->
    Value;
read(date_time, Value, Path) when is_binary(Value) ->
    time(Value, Path);
read(texts, Value, _) when is_binary(Value) ->
    [Value];
read(texts, Value, Path) ->
    read({list, string}, Value, Path);
read(secret_texts, Value, Path) when is_map(Value) ->
    read({map, string}, Value, Path);
read(Type, Value, _) when is_binary(Value), Type =:= string orelse Type =:= secret_texts ->
    Value;
read(Type, _, Path) ->
    unexpected(Path, [~"is not ", expected(Type)]).

%% A model of a reply has every field. A model for both directions leaves out what is not set, so
%% that a caller can send it back as it is. A field that is always sent has its default there.
read_field({Key, Name, Type, Flags}, Direction, Model, Path) ->
    Required = lists:member(required, Flags),
    case Model of
        #{Name := Value} when Value =/= null ->
            [{Key, hide(Flags, read(Type, Value, at(Path, Name)))}];
        #{Name := null} when Required ->
            lists:member(nullable, Flags) orelse unexpected(at(Path, Name), ~"is null"),
            [{Key, null}];
        #{} when Required ->
            unexpected(at(Path, Name), ~"is missing");
        #{} when Direction =:= both ->
            [{Key, Default} || {always, Default} <- Flags];
        #{} ->
            [{Key, default(Type, Flags, at(Path, Name))}]
    end.

default(Type, Flags, Path) ->
    case lists:keyfind(default, 1, Flags) of
        {default, Json} -> hide(Flags, read(Type, Json, Path));
        false -> null
    end.

hide(Flags, Value) ->
    case lists:member(secret, Flags) orelse lists:member(redacted, Flags) of
        true -> permitio_hidden:wrap(Value);
        false -> Value
    end.

%% The API leaves the zone out of some times, which are then in UTC.
time(Text, Path) ->
    Pattern =
        "^(\\d{4})-(\\d\\d)-(\\d\\d)[Tt](?:[01]\\d|2[0-3]):[0-5]\\d:(?:[0-5]\\d|60)(?:\\.\\d+)?"
        "([Zz]|[+-](?:[01]\\d|2[0-3]):[0-5]\\d)?$",
    maybe
        {match, [Zone | Date]} ?=
            re:run(Text, Pattern, [dollar_endonly, {capture, [4, 1, 2, 3], binary}]),
        true ?= calendar:valid_date(list_to_tuple([binary_to_integer(Part) || Part <- Date])),
        case Zone of
            <<>> -> <<Text/binary, "Z">>;
            _ -> Text
        end
    else
        _ -> unexpected(Path, [~"is not ", expected(date_time)])
    end.

%% The texts of the fields that are marked as secret, to keep them out of messages.
-spec secrets(permitio_model_specs:type(), permitio_json:json()) -> [binary()].
secrets({model, Model}, Value) when is_map(Value) ->
    {_, Fields} = permitio_model_specs:model(Model),
    lists:append([
        case lists:member(secret, Flags) of
            true -> all_texts(maps:get(Name, Value));
            false -> secrets(Type, maps:get(Name, Value))
        end
     || {_, Name, Type, Flags} <- Fields, is_map_key(Name, Value)
    ]);
secrets({list, Type}, Value) when is_list(Value) ->
    lists:flatmap(fun(Item) -> secrets(Type, Item) end, Value);
secrets({map, Type}, Value) when is_map(Value) ->
    secrets({list, Type}, maps:values(Value));
secrets(_, _) ->
    [].

all_texts(Value) when is_binary(Value) -> [Value];
all_texts(Value) when is_map(Value) -> lists:flatmap(fun all_texts/1, maps:values(Value));
all_texts(null) -> [].

%%% Messages

expected(boolean) -> ~"true or false";
expected(integer) -> ~"an integer";
expected(number) -> ~"a number";
expected(string) -> ~"text";
expected(date_time) -> ~"a time";
expected(secret_texts) -> ~"text or a map";
expected({list, _}) -> ~"a list";
expected({map, _}) -> ~"a map";
expected({model, _}) -> ~"a map".

%% The path of a field. An empty path is the whole value.
-spec at(Path :: iodata(), atom() | binary()) -> iodata().
at(Path, Key) when is_atom(Key) -> at(Path, atom_to_binary(Key));
at(~"", Name) -> Name;
at(Path, Name) -> [Path, $., Name].

%% The path of an item of a list, counted from 0.
-spec at_index(Path :: iodata(), non_neg_integer()) -> iodata().
at_index(Path, Index) ->
    [Path, $[, integer_to_binary(Index), $]].

-spec refuse(Path :: iodata(), Problem :: iodata()) -> no_return().
refuse(Path, Problem) ->
    throw({invalid_argument, iolist_to_binary([Path, $\s, Problem])}).

-spec unexpected(Path :: iodata(), Problem :: iodata()) -> no_return().
unexpected(~"", Problem) ->
    unexpected(~"the reply", Problem);
unexpected(Path, Problem) ->
    throw({unexpected_response, iolist_to_binary([Path, $\s, Problem])}).
