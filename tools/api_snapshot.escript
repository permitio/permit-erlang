#!/usr/bin/env escript
%% -*- erlang -*-
%% Keeps api/permitio.txt, the list of all that a user can call or name. A line that changed or that
%% is gone can break the code of a user. Run it with OTP 29 in the folder of the repository:
%%
%%     escript tools/api_snapshot.escript write
%%     escript tools/api_snapshot.escript check
%%
%% `check` fails if the list is not current. Both fail if a public function has no specification, or
%% if a public type or specification names a type that a user cannot see.
-mode(compile).

-define(SNAPSHOT, "api/permitio.txt").

main(["write"]) ->
    Text = snapshot(),
    ok = filelib:ensure_dir(?SNAPSHOT),
    ok = file:write_file(?SNAPSHOT, Text);
main(["check"]) ->
    Text = snapshot(),
    case file:read_file(?SNAPSHOT) of
        {ok, Text} ->
            ok;
        {ok, Old} ->
            fail([
                [?SNAPSHOT, " is not current. Read this difference, and then run `write`:\n"],
                [["- ", Entry, "\n"] || Entry <- entries(Old) -- entries(Text)],
                [["+ ", Entry, "\n"] || Entry <- entries(Text) -- entries(Old)]
            ]);
        {error, _} ->
            fail(["There is no ", ?SNAPSHOT, ". Run `write`.\n"])
    end;
main(_) ->
    fail("Usage: escript tools/api_snapshot.escript write | check\n").

fail(Text) ->
    ok = file:write(standard_error, unicode:characters_to_binary(Text)),
    halt(1).

%% The types, callbacks and functions of the text, each with the name of its module.
entries(Text) ->
    [_ | Modules] = binary:split(Text, ~"\n-module(", [global]),
    [
        <<Module/binary, ": -", (string:trim(Entry))/binary>>
     || [Module, Rest] <- [binary:split(Section, ~").") || Section <- Modules],
        Entry <- tl(binary:split(Rest, ~"\n-", [global]))
    ].

snapshot() ->
    Modules = lists:sort([module(File) || File <- filelib:wildcard("src/**/*.erl")]),
    Public = [Module || {_, #{is_public := true}} = Module <- Modules],
    Types = [{Name, Type} || {Name, #{types := Types}} <- Public, {Type, _} <- Types],
    case {Public, lists:append([problems(Module, Types, Modules) || Module <- Public])} of
        {[], _} ->
            fail("There is no module in src. Run this in the folder of the repository.\n");
        {_, []} ->
            unicode:characters_to_binary([
                "%% Written by `escript tools/api_snapshot.escript write`. Do not edit.\n",
                [text(Module) || Module <- Public]
            ]);
        {_, Problems} ->
            fail([[Problem, "\n"] || Problem <- Problems])
    end.

%% The exported types, callbacks and functions of a module, each with its form or `none`.
module(File) ->
    Forms = forms(File),
    [Name] = values(module, Forms),
    Specs = maps:from_list([
        {Key, Form}
     || {attribute, _, spec, {Key, _}} = Form <- Forms
    ]),
    Types = [
        {{Type, length(Variables)}, Form}
     || {attribute, _, Kind, {Type, _, Variables}} = Form <- Forms,
        lists:member(Kind, [type, opaque, nominal])
    ],
    {Name, #{
        is_public => values(moduledoc, Forms) =/= [false],
        types => exported(export_type, lists:sort(Types), Forms),
        callbacks => lists:sort([
            {Key, Form}
         || {attribute, _, callback, {Key, _}} = Form <- Forms
        ]),
        functions => [
            {Key, maps:get(Key, Specs, none)}
         || {Key, _} <- exported(export, lists:sort(functions(Forms, shown)), Forms)
        ]
    }}.

forms(File) ->
    {ok, Forms} = epp:parse_file(File, []),
    case [Error || {error, Error} <- Forms] of
        [] ->
            Forms;
        [{Location, Reader, Problem} | _] ->
            Line = integer_to_list(erl_anno:line(Location)),
            fail([File, ":", Line, ": ", Reader:format_error(Problem), "\n"])
    end.

values(Attribute, Forms) ->
    [Value || {attribute, _, Name, Value} <- Forms, Name =:= Attribute].

exported(Attribute, Found, Forms) ->
    Exports = lists:append(values(Attribute, Forms)),
    [Entry || {Key, _} = Entry <- Found, lists:member(Key, Exports)].

%% The functions without those that have `-doc false`.
functions([{attribute, _, doc, false} | Forms], _) ->
    functions(Forms, hidden);
functions([{attribute, _, spec, _} | Forms], Doc) ->
    functions(Forms, Doc);
functions([{function, _, _, _, _} | Forms], hidden) ->
    functions(Forms, shown);
functions([{function, _, Name, Arity, _} | Forms], shown) ->
    [{{Name, Arity}, none} | functions(Forms, shown)];
functions([_ | Forms], _) ->
    functions(Forms, shown);
functions([], _) ->
    [].

%% What is wrong

problems(
    {Name, #{types := Types, callbacks := Callbacks, functions := Functions}}, Public, Modules
) ->
    [
        [name(Name, Key), Problem]
     || {Key, Form} <- Types ++ Callbacks ++ Functions,
        Problem <- problems(Form, Name, Public, Modules)
    ].

problems(none, _, _, _) ->
    [" has no specification"];
problems({attribute, _, opaque, _}, _, _, _) ->
    [];
problems({attribute, _, _, Definition}, Name, Public, Modules) ->
    [
        [" names the type ", name(Module, Type), ", which is not public"]
     || {Module, Type} <- lists:usort(types(Definition, Name)),
        lists:keymember(Module, 1, Modules),
        not lists:member({Module, Type}, Public)
    ].

%% The types that a definition names. Those without a module are of the module `Own`.
types({remote_type, _, [{atom, _, Module}, {atom, _, Type}, Arguments]}, Own) ->
    [{Module, {Type, length(Arguments)}} | types(Arguments, Own)];
types({user_type, _, Type, Arguments}, Own) ->
    [{Own, {Type, length(Arguments)}} | types(Arguments, Own)];
types(Parts, Own) when is_tuple(Parts) ->
    types(tuple_to_list(Parts), Own);
types(Parts, Own) when is_list(Parts) ->
    lists:append([types(Part, Own) || Part <- Parts]);
types(_, _) ->
    [].

name(Module, {Name, Arity}) ->
    io_lib:format("~ts:~ts/~b", [Module, Name, Arity]).

%% The text

text({Name, #{types := Types, callbacks := Callbacks, functions := Functions}}) ->
    [
        ["\n-module(", atom_to_list(Name), ").\n"],
        [text_of(Form) || {_, Form} <- Types ++ Callbacks ++ Functions]
    ].

%% What an opaque type is made of can change.
text_of({attribute, _, opaque, {Name, _, Variables}}) ->
    Names = lists:join(", ", [atom_to_list(Variable) || {var, _, Variable} <- Variables]),
    ["-opaque ", atom_to_list(Name), "(", Names, ").\n"];
text_of(Form) ->
    erl_pp:form(Form, [{linewidth, 100}, {encoding, utf8}]).
