-module(permitio_source_tests).
-moduledoc false.
%% Rules for the code that the compiler, xref and Dialyzer do not check.
-include_lib("eunit/include/eunit.hrl").

-define(MAX_LINE, 100).
-define(MAX_PARAMETERS, 5).

%% The only functions that catch everything: they run a connection, the lookup of the scope, and the
%% logger of the user. They drop the reason and the stack trace, because both can hold the request.
-define(CATCH_ALL, [
    "permitio_call:report/3",
    "permitio_client:look_up/3",
    "permitio_http:init/1",
    "permitio_http:safely/1"
]).

%% New atoms are never freed. The last two switch off the checks of a TLS certificate.
-define(FORBIDDEN_ATOMS, [
    binary_to_atom,
    binary_to_existing_atom,
    list_to_atom,
    list_to_existing_atom,
    binary_to_term,
    disable,
    verify_none
]).
%% The SDK prints nothing, and logs only through the logger of its options.
-define(FORBIDDEN_MODULES, [io, logger, error_logger, erl_eval]).

source_test_() ->
    Files = filelib:wildcard("src/**/*.erl"),
    [
        ?_assertNotEqual([], Files),
        [{File, ?_assertEqual([], problems(File))} || File <- Files],
        {"catch _:_",
            ?_assertEqual(?CATCH_ALL, lists:append([catch_all(forms(File)) || File <- Files]))}
    ].

lines_are_short_test_() ->
    [
        {File, ?_assertEqual([], long_lines(File))}
     || Folder <- ["test", "examples", "tools"],
        File <- filelib:wildcard(Folder ++ "/*.{erl,escript}")
    ].

%% A rule that finds nothing in bad code would find nothing in the SDK either.
finds_a_problem_test_() ->
    Keeps = "a catch keeps the reason of an error or the stack trace, which can hold a secret",
    [
        {Problem, ?_assertEqual([Problem], problems_of(["-module(bad)." | Lines]))}
     || {Problem, Lines} <- [
            {"line 1: the module has no moduledoc", []},
            {"line 5: a/0 has no doc", [
                "-moduledoc \"x\".", "-export([a/0]).", "-spec a() -> ok.", "a() -> ok."
            ]},
            {"line 5: a/0 has no spec", [
                "-moduledoc \"x\".", "-export([a/0]).", "-doc \"x\".", "a() -> ok."
            ]},
            {"line 4: a/0 has no spec", ["-moduledoc false.", "-export([a/0]).", "a() -> ok."]},
            {"line 3: a/6 has more than 5 parameters", [
                "-moduledoc false.", "a(_, _, _, _, _, _) -> ok."
            ]},
            {"line 3: has more than 100 characters", [
                "-moduledoc false.", lists:duplicate(101, $%)
            ]},
            {"line 3: the old catch hides which errors it means. Use try", [
                "-moduledoc false.", "a(B) -> catch B()."
            ]},
            {"line 3: uses the module io", [
                "-moduledoc false.", "a(B) -> [io:format(X) || X <- B]."
            ]},
            {"line 3: uses the module logger", ["-moduledoc false.", "a() -> fun logger:log/2."]},
            {"line 3: uses binary_to_atom", [
                "-moduledoc false.", "a(B) -> lists:map(fun binary_to_atom/1, B)."
            ]},
            {"line 3: uses list_to_existing_atom", [
                "-moduledoc false.", "a(B) -> erlang:list_to_existing_atom(B)."
            ]},
            {"line 3: uses verify_none", ["-moduledoc false.", "a() -> {verify, verify_none}."]},
            {"line 5: " ++ Keeps, [
                "-moduledoc false.", "a(B) ->", "  try B()", "  catch error:{badarg, X} -> X end."
            ]},
            {"line 5: " ++ Keeps, [
                "-moduledoc false.", "a(B) ->", "  try B()", "  catch throw:_:Stack -> Stack end."
            ]},
            {"line 2: the code in the doc calls lists:mop/1, which is not there", [
                "-moduledoc \"\"\"", "```erlang", "lists:mop([])", "```", "\"\"\"."
            ]},
            {"line 2: the code in the doc calls no_such_module:a/0, which is not there", [
                "-moduledoc \"\"\"", "```erlang", "no_such_module:a()", "```", "\"\"\"."
            ]},
            {"line 2: the code in the doc is wrong, line 2: syntax error before: '.'", [
                "-moduledoc \"\"\"", "```erlang", "a(", "```", "\"\"\"."
            ]}
        ]
    ].

finds_nothing_in_good_code_test() ->
    Code =
        ~"""
        -module(good).
        -moduledoc "x".
        -behaviour(supervisor).
        -export([a/1, b/0, init/1]).
        -doc "é".
        -spec a(fun(() -> T)) -> T.
        a(B) ->
            try
                B()
            catch
                throw:{stop, Reason} -> Reason;
                error:_ -> error
            end.
        -doc false.
        -spec b() -> ok.
        b() -> c(1, 2, 3, 4, 5).
        c(_, _, _, _, _) -> ok.
        init(_) -> ignore.
        """,
    ?assertEqual([], problems_of([Code])).

problems_of(Lines) ->
    permitio_files:with(#{"code.erl" => lists:join("\n", Lines)}, fun(Folder) ->
        problems(filename:join(Folder, "code.erl"))
    end).

problems(File) ->
    Forms = forms(File),
    long_lines(File) ++
        [
            unicode:characters_to_list(io_lib:format("line ~b: ~ts", [erl_anno:line(Anno), Text]))
         || {Anno, Text} <- lists:append([
                without_docs(Forms),
                without_spec(Forms),
                many_parameters(Forms),
                expressions(Forms),
                code_in_docs(Forms)
            ])
        ].

forms(File) ->
    {ok, Forms} = epp:parse_file(File, []),
    Forms.

long_lines(File) ->
    {ok, Text} = file:read_file(File),
    [
        lists:concat(["line ", Number, ": has more than ", ?MAX_LINE, " characters"])
     || {Number, Line} <- lists:enumerate(binary:split(Text, ~"\n", [global])),
        string:length(Line) > ?MAX_LINE
    ].

%% Docs and specifications

without_docs(Forms) ->
    case [Doc || {attribute, _, moduledoc, Doc} <- Forms] of
        [] -> [{erl_anno:new(1), "the module has no moduledoc"}];
        [false] -> [];
        [_] -> [{Anno, [name(Key), " has no doc"]} || {Key, Anno, none} <- exported(Forms)]
    end.

without_spec(Forms) ->
    Specs = [Key || {attribute, _, spec, {Key, _}} <- Forms],
    [
        {Anno, [name(Key), " has no spec"]}
     || {Key, Anno, _} <- exported(Forms), not lists:member(Key, Specs)
    ].

%% The exported functions, with the docs that stand before each, or `none`. The callbacks of a
%% behaviour are for OTP.
exported(Forms) ->
    Exports = lists:append([Keys || {attribute, _, export, Keys} <- Forms]),
    Callbacks = lists:append([
        Behaviour:behaviour_info(callbacks)
     || {attribute, _, behaviour, Behaviour} <- Forms
    ]),
    [
        Function
     || {Key, _, _} = Function <- with_docs(Forms, none), lists:member(Key, Exports -- Callbacks)
    ].

with_docs([{attribute, _, doc, Doc} | Rest], _) ->
    with_docs(Rest, Doc);
with_docs([{attribute, _, spec, _} | Rest], Doc) ->
    with_docs(Rest, Doc);
with_docs([{function, Anno, Name, Arity, _} | Rest], Doc) ->
    [{{Name, Arity}, Anno, Doc} | with_docs(Rest, none)];
with_docs([_ | Rest], _) ->
    with_docs(Rest, none);
with_docs([], _) ->
    [].

name({Name, Arity}) ->
    io_lib:format("~ts/~b", [Name, Arity]).

many_parameters(Forms) ->
    [
        {Anno, io_lib:format("~ts/~b has more than ~b parameters", [Name, Arity, ?MAX_PARAMETERS])}
     || {function, Anno, Name, Arity, _} <- Forms, Arity > ?MAX_PARAMETERS
    ].

%% Code that a user copies from the docs has to compile, and to call functions that are there.
code_in_docs(Forms) ->
    [
        {Anno, Problem}
     || {attribute, Anno, Kind, Doc} <- Forms,
        Kind =:= doc orelse Kind =:= moduledoc,
        is_list(Doc) orelse is_binary(Doc),
        {~"erlang", _, _} = Block <- permitio_markdown:blocks(unicode:characters_to_binary(Doc)),
        Problem <- problems_of_code(permitio_markdown:compile(Block))
    ].

problems_of_code({error, Problems}) ->
    [[~"the code in the doc is wrong, ", Problem] || Problem <- Problems];
problems_of_code({ok, #{calls := Calls}}) ->
    [
        io_lib:format("the code in the doc calls ~ts:~ts/~b, which is not there", [M, F, A])
     || {M, F, A} <- Calls,
        code:ensure_loaded(M) =/= {module, M} orelse not erlang:function_exported(M, F, A)
    ].

%% Expressions

expressions(Forms) ->
    lists:append([walk(Form, fun expression/1) || {function, _, _, _, _} = Form <- Forms]).

expression({'catch', Anno, _}) ->
    [{Anno, "the old catch hides which errors it means. Use try"}];
expression({remote, Anno, {atom, _, Module}, _}) ->
    [
        {Anno, ["uses the module ", atom_to_list(Module)]}
     || lists:member(Module, ?FORBIDDEN_MODULES)
    ];
expression({'fun', Anno, {function, {atom, _, _} = Module, Name, _}}) ->
    expression({remote, Anno, Module, Name});
expression({'fun', Anno, {function, Name, _}}) ->
    expression({atom, Anno, Name});
expression({atom, Anno, Atom}) ->
    [{Anno, ["uses ", atom_to_list(Atom)]} || lists:member(Atom, ?FORBIDDEN_ATOMS)];
expression({'try', _, _, _, Clauses, _}) ->
    [
        {Anno, "a catch keeps the reason of an error or the stack trace, which can hold a secret"}
     || {clause, Anno, [{tuple, _, [Class, Reason, Stack]}], _, _} <- Clauses,
        keeps(Class, Reason, Stack)
    ];
expression(_) ->
    [].

%% What the SDK throws itself can be read.
keeps({atom, _, throw}, _, Stack) -> names(Stack);
keeps(_, Reason, Stack) -> names(Reason) orelse names(Stack).

names(Pattern) ->
    [] =/= walk(Pattern, fun(Part) -> [Name || {var, _, Name} <- [Part], Name =/= '_'] end).

catch_all(Forms) ->
    [Module] = [Module || {attribute, _, module, Module} <- Forms],
    [
        lists:concat([Module, ":", Name, "/", Arity])
     || {function, _, Name, Arity, _} = Function <- Forms, _ <- walk(Function, fun everything/1)
    ].

everything({'try', _, _, _, Clauses, _}) ->
    [
        everything
     || {clause, _, [{tuple, _, [{var, _, '_'}, {var, _, '_'}, _]}], _, _} <- Clauses
    ];
everything(_) ->
    [].

%% What the function finds in a term and in all its parts.
walk(Term, Find) ->
    Parts =
        if
            is_tuple(Term) -> tuple_to_list(Term);
            is_list(Term) -> Term;
            true -> []
        end,
    Find(Term) ++ lists:append([walk(Part, Find) || Part <- Parts]).
