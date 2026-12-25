-module(permitio_migration_tests).
-moduledoc false.
%% Compares MIGRATION.md and the skill that applies it with the SDK, and runs their code.
-include_lib("eunit/include/eunit.hrl").

-define(GUIDE, "MIGRATION.md").
-define(SKILL, ".agents/skills/permit-erlang-migrate/SKILL.md").
-define(ON_GITHUB, "https://github.com/permitio/permit-erlang/blob/main/").

%% An ID never changes its meaning, because others name it. A new entry gets a new one.
-define(SECTIONS, [
    {~"Changes that the compiler does not report", 1, 12},
    {~"Setup", 20, 22},
    {~"Calls and models", 23, 25},
    {~"Calls without a replacement", 27, 27},
    {~"From raw HTTP calls", 26, 26}
]).

%% The functions of the old client with a successor, and those without one.
-define(REPLACED, 92).
-define(WITHOUT_SUCCESSOR, 61).

%% Entries

the_ids_are_the_known_ones_test() ->
    Expected = [
        {Section, [id(Number) || Number <- lists:seq(First, Last)]}
     || {Section, First, Last} <- ?SECTIONS
    ],
    Found = [
        {Section, Ids}
     || Part <- tl(re:split(guide(), ~"(?m)^## ")),
        [Section, Text] <- [binary:split(Part, ~"\n")],
        Ids <- [lists:append(matches(Text, ~"(?m)^### (ERL-[\\d-]+): \\S"))],
        Ids =/= []
    ],
    ?assertEqual(Expected, Found).

id(Number) ->
    iolist_to_binary(io_lib:format("ERL-1-~2..0b", [Number])).

each_entry_has_old_and_new_code_test_() ->
    Pair = ~"(?s)\nBefore:\n\n```erlang\n.+?\n```\n.*?\n1\\.0:\n\n```erlang\n.+?\n```\n",
    [{Id, ?_assertMatch({match, _}, re:run(entry(Id), Pair))} || Id <- ids()].

ids() ->
    lists:append(matches(guide(), ~"(?m)^### (ERL-[\\d-]+)")).

entry(Id) ->
    [_, After] = binary:split(guide(), <<"\n### ", Id/binary>>),
    hd(re:split(After, ~"\n###? ")).

%% Code

%% A server answers with the replies of the wire cases, and allows every check.
new_code_runs_test_() ->
    Blocks = [Block || {Name, {~"erlang", _, _} = Block} <- blocks(), Name =/= ~"Before:"],
    [
        ?_assert(length(Blocks) > 20),
        [{line(Block), {spawn, {timeout, 30, fun() -> run(Block) end}}} || Block <- Blocks]
    ].

run({_, _, Code} = Block) ->
    with_code(Block, fun(Module, Needs) ->
        with_server(fun() ->
            %% A proxy needs the real address. No request is sent when a client starts.
            _ = [os:unsetenv("PERMIT_API_URL") || has(Code, ~"_proxy => ")],
            _ = [permitio:start_link(#{name => my_permit}) || not has(Code, ~"name => my_permit")],
            case erlang:function_exported(Module, init, 1) of
                true ->
                    {ok, {_, [#{start := {Started, Function, Arguments}}]}} = Module:init([]),
                    ?assertMatch({ok, _}, apply(Started, Function, Arguments));
                false ->
                    permitio_replies:without_errors(fun() ->
                        apply(Module, run, [value(Name) || Name <- Needs])
                    end)
            end
        end)
    end).

%% The variables that the reader has.
value('Client') -> my_permit;
value('Key') -> ~"permit_key_FAKEFAKEFAKE";
value('LastName') -> undefined;
value('User') -> element(2, {ok, _} = permitio_users:get(my_permit, ~"alice"));
value(_) -> ~"alice".

%% The old client is not here, so its calls are compared with the tables of the guide.
old_code_calls_functions_of_the_tables_test_() ->
    Known = old_functions(),
    Blocks = [Block || {~"Before:", {~"erlang", _, _} = Block} <- blocks()],
    [
        ?_assertEqual(length(ids()), length(Blocks)),
        [
            {line(Block), fun() ->
                {ok, #{calls := Calls}} = permitio_markdown:compile(Block),
                Names = [
                    {text(Module), text(Function), Arity}
                 || {Module, Function, Arity} <- Calls,
                    lists:prefix("openapi_", atom_to_list(Module)),
                    {Function, Arity} =/= {encode, 1}
                ],
                %% The second form of a function takes a map of options as its last argument.
                ?assertEqual(
                    [],
                    [
                        Name
                     || {Module, Function, Arity} = Name <- Names,
                        not lists:member(Name, Known),
                        not lists:member({Module, Function, Arity - 1}, Known)
                    ]
                )
            end}
         || Block <- Blocks
        ]
    ].

%% Tables of functions

old_functions() ->
    [Old || {Old, _} <- replaced()] ++ without_successor().

replaced() ->
    Pattern = [
        ~"(?m)^\\| `(openapi_\\w+):(\\w+)/(\\d)` \\| `(permitio\\w*):(\\w+)/(\\d)` \\|$"
    ],
    [
        {
            {Module, Function, binary_to_integer(Arity)},
            {NewModule, NewFunction, binary_to_integer(NewArity)}
        }
     || [Module, Function, Arity, NewModule, NewFunction, NewArity] <- matches(
            entry(~"ERL-1-23"), Pattern
        )
    ].

without_successor() ->
    [
        {Module, Function, binary_to_integer(Arity)}
     || [Module, Functions] <- matches(
            entry(~"ERL-1-27"), ~"(?m)^\\| `(openapi_\\w+)`: ([^|]+) \\|"
        ),
        [Function, Arity] <- matches(Functions, ~"`(\\w+)/(\\d)`")
    ].

each_old_function_is_there_once_test() ->
    All = old_functions(),
    ?assertEqual(?REPLACED, length(replaced())),
    ?assertEqual(?WITHOUT_SUCCESSOR, length(without_successor())),
    ?assertEqual([], All -- lists:usort(All)).

%% Both clients have the names of the operations from the same API.
a_new_function_does_the_same_as_the_old_one_test() ->
    Operations =
        #{
            Id => {module(Operation), snake(Method)}
         || #{~"id" := Id, ~"method" := Method} = Operation <- operations()
        },
    ?assertEqual(
        [],
        [
            {Old, New, Expected}
         || {{_, Old, _}, {Module, Function, _} = New} <- replaced(),
            Expected <- [maps:get(Old, Operations, none)],
            Expected =/= {Module, Function}
        ]
    ).

%% Names

%% Everything that the text calls a part of the SDK is there.
names_of_the_sdk_exist_test_() ->
    Spans = [Span || {Span, _} <- spans(guide()) ++ spans(read(?SKILL)), has(Span, ~"permitio")],
    [?_assert(length(Spans) > 150)] ++
        [{binary_to_list(Span), ?_assertEqual([], missing(Span))} || Span <- lists:usort(Spans)].

missing(<<"t:", Type/binary>>) ->
    [Module, Name] = binary:split(hd(binary:split(Type, ~"/")), ~":"),
    [Type || not lists:member(Name, types(Module))];
missing(Span) ->
    Names = matches(Span, ~"\\b(permitio\\w*):(\\w+)(?:/(\\d))?"),
    Modules = lists:append(matches(Span, ~"\\b(permitio\\w*)\\b(?!:)")),
    [Name || Name <- Modules, not is_module(Name)] ++
        [Name || Name <- Names, not is_function_of_the_sdk(Name)] ++
        wrong_calls(Span).

is_module(Name) ->
    code:ensure_loaded(atom(Name)) =:= {module, atom(Name)}.

is_function_of_the_sdk([Module, Name | Arity]) ->
    is_module(Module) andalso
        lists:any(
            fun({Function, Number}) ->
                text(Function) =:= Name andalso
                    (Arity =:= [] orelse Arity =:= [integer_to_binary(Number)])
            end,
            (atom(Module)):module_info(exports)
        ).

%% A whole call says how many arguments the function has. One in Elixir starts with a colon.
wrong_calls(<<":", _/binary>>) ->
    [];
wrong_calls(Span) ->
    case has(Span, ~"(") andalso not has(Span, ~"...") of
        true ->
            {ok, #{calls := Calls}} = permitio_markdown:compile({~"erlang", 1, Span}),
            wrong(Calls);
        false ->
            []
    end.

wrong(Calls) ->
    [
        Call
     || {Module, Function, Arity} = Call <- Calls,
        lists:prefix("permitio", atom_to_list(Module)),
        code:ensure_loaded(Module) =/= {module, Module} orelse
            not erlang:function_exported(Module, Function, Arity)
    ].

%% Names that are not of this SDK.
-define(OTHER_NAMES, [
    ~"ok",
    ~"true",
    ~"false",
    ~"null",
    ~"undefined",
    ~"nil",
    ~"undef",
    ~"case",
    ~"case_clause",
    ~"default",
    ~"main",
    ~"deps",
    ~"applications",
    ~"hackney",
    ~"httpc",
    ~"jsx",
    ~"json",
    ~"ctx",
    ~"cfg",
    ~"openapi",
    ~"host",
    ~"auth",
    ~"extends",
    ~"when",
    ~"hackney_opts",
    ~"http_proxy",
    ~"https_proxy"
]).

options_and_fields_exist_test_() ->
    Known = known_names(),
    Words = [
        {Line, Word}
     || {Word, Line} <- spans(guide()),
        re:run(Word, ~"^[a-z]\\w*$", [{capture, none}]) =:= match,
        not has(Word, ~"permitio"),
        string:prefix(Word, "openapi_") =:= nomatch
    ],
    [?_assert(length(Words) > 50)] ++
        [
            {
                binary_to_list(<<Word/binary, " in: ", Line/binary>>),
                ?_assert(lists:member(Word, Known))
            }
         || {Line, Word} <- Words
        ].

%% Some fields have another name in the JSON of the API, and so in the replies of the old client.
each_field_with_another_name_is_in_a_table_test_() ->
    #{~"models" := Models} = json:decode(read("api-specs/ir.json")),
    Renamed = lists:usort([
        {Name, New}
     || #{~"kind" := ~"object", ~"fields" := Fields} <- Models,
        #{~"name" := Name, ~"sdk_name" := New} <- Fields,
        Name =/= New
    ]),
    Rows = [
        {in_code_marks(Before), in_code_marks(After)}
     || [Before, After] <- matches(guide(), ~"(?m)^\\| (.+?) \\| (.+) \\|$")
    ],
    [
        ?_assert(length(Renamed) > 5),
        [
            {
                binary_to_list(Name),
                ?_assertNotEqual([], [
                    Row
                 || {Before, After} = Row <- Rows,
                    lists:member(Name, Before),
                    lists:member(New, After)
                ])
            }
         || {Name, New} <- Renamed
        ]
    ].

known_names() ->
    {ok, Forms} = epp:parse_file("src/generated/permitio_model_specs.erl", []),
    [Clauses] = [Clauses || {function, _, model, 1, Clauses} <- Forms],
    Fields = [
        Key
     || {clause, _, [{atom, _, Model}], _, _} <- Clauses,
        {_, Specs} <- [permitio_model_specs:model(Model)],
        {Key, _, _, _} <- Specs
    ],
    Filters = [Name || #{~"query" := Query} <- operations(), #{~"name" := Name} <- Query],
    Functions = [
        Function
     || Service <- lists:usort([atom(module(Operation)) || Operation <- operations()]),
        {Function, _} <- Service:module_info(exports)
    ],
    Types = [client_options, error, error_kind, scope, page],
    ?OTHER_NAMES ++ Filters ++
        [text(Name) || Name <- Fields ++ Functions ++ lists:flatmap(fun atoms/1, Types)].

%% The options, the fields and the values that a type of the SDK names.
atoms(client_options) -> atoms(type("src/permitio.erl", options));
atoms(page) -> atoms(type("src/permitio_pages.erl", page));
atoms(Name) when is_atom(Name) -> atoms(type("src/permitio.erl", Name));
atoms({atom, _, Name}) -> [Name];
atoms(Type) when is_tuple(Type) -> atoms(tuple_to_list(Type));
atoms([Part | Rest]) when is_tuple(Part); is_list(Part) -> atoms(Part) ++ atoms(Rest);
atoms([_ | Rest]) -> atoms(Rest);
atoms([]) -> [].

type(File, Name) ->
    {ok, Forms} = epp:parse_file(File, []),
    [Type] = [Type || {attribute, _, type, {Known, Type, _}} <- Forms, Known =:= Name],
    Type.

types(Module) ->
    [File] = filelib:wildcard("src/**/" ++ binary_to_list(Module) ++ ".erl"),
    {ok, Forms} = epp:parse_file(File, []),
    [
        text(Name)
     || {attribute, _, Kind, {Name, _, _}} <- Forms, Kind =:= type orelse Kind =:= opaque
    ].

%% The code in the text and the tables that is about 1.0, each with its line. The first column of a
%% table with the title Before is about the old client.
spans(Text) ->
    Prose = replace(Text, ~"(?ms)^ *```.*?^ *```$", ~""),
    spans_of(binary:split(Prose, ~"\n", [global])).

spans_of([]) ->
    [];
spans_of([<<"| Before", _/binary>> | Rest]) ->
    {Rows, After} = lists:splitwith(fun(Line) -> string:prefix(Line, "|") =/= nomatch end, Rest),
    [
        {Span, Row}
     || Row <- Rows,
        [New] <- matches(Row, ~"^\\|.*? \\| (.*)$"),
        Span <- in_code_marks(New)
    ] ++ spans_of(After);
spans_of([Line | Rest]) ->
    [{Span, Line} || Span <- in_code_marks(Line)] ++ spans_of(Rest).

in_code_marks(Text) ->
    lists:append(matches(Text, ~"`([^`]+)`")).

%% Routes

each_route_of_the_pdp_has_its_function_test_() ->
    Rows = routes(~"The calls to the PDP:"),
    [
        {
            binary_to_list(Path),
            ?_assert(lists:any(fun(Row) -> leads_to(Row, Operation) end, Rows))
        }
     || #{~"server" := ~"pdp", ~"path" := Path} = Operation <- operations()
    ].

leads_to({Route, New}, #{~"method" := Name, ~"path" := Path} = Operation) ->
    #{~"http_method" := Method} = Operation,
    Function = <<"`", (module(Operation))/binary, ":", (snake(Name))/binary, "`">>,
    Module = <<"`", (module(Operation))/binary, "`">>,
    case binary:split(Route, ~"*") of
        [Route] -> Route =:= <<Method/binary, " ", Path/binary>> andalso has(New, Function);
        [Start, ~""] -> string:prefix(Path, Start) =/= nomatch andalso has(New, Module)
    end.

each_route_of_the_api_has_its_module_test_() ->
    Rows = [
        {Route, New}
     || {Routes, New} <- routes(~"For the Permit API,"), [Route] <- matches(Routes, ~"(/v2\\S*)")
    ],
    [
        ?_assert(length(Rows) > 30),
        [
            {binary_to_list(Path), ?_assertEqual(named(Operation), longest(Path, Rows))}
         || #{~"server" := ~"api", ~"path" := Path} = Operation <- operations()
        ]
    ].

named(#{~"service" := ~"permit", ~"method" := ~"getScope"}) -> ~"`permitio:get_scope/1`";
named(Operation) -> <<"`", (module(Operation))/binary, "`">>.

longest(Path, Rows) ->
    Fitting = [
        {byte_size(Route), New}
     || {Route, New} <- Rows,
        Pattern <- [replace(Route, ~"\\{\\w+\\}", ~"[^/]+")],
        re:run(Path, [$^, Pattern, ~"(/|$)"], [{capture, none}]) =:= match
    ],
    element(2, lists:max(Fitting)).

%% The rows of the first table after a text of the last entry.
routes(Text) ->
    [_, After] = binary:split(entry(~"ERL-1-26"), <<"\n", Text/binary>>),
    [_, Table] = binary:split(After, ~"| --- | --- |\n"),
    [
        {replace(Route, ~"`", ~""), New}
     || [Route, New] <- matches(hd(binary:split(Table, ~"\n\n")), ~"(?m)^\\| (.+?) \\| (.+?) \\|$")
    ].

operations() ->
    #{~"operations" := Operations} = json:decode(read("api-specs/ir.json")),
    Operations.

module(#{~"service" := ~"permit"}) -> ~"permitio";
module(#{~"service" := ~"authZen"}) -> ~"permitio_authzen";
module(#{~"service" := Service}) -> <<"permitio_", (snake(Service))/binary>>.

snake(Name) ->
    string:lowercase(replace(Name, ~"[A-Z]", ~"_&")).

%% Links

links_lead_somewhere_test_() ->
    {ok, Config} = file:consult("rebar.config"),
    {extras, Extras} = lists:keyfind(extras, 1, proplists:get_value(ex_doc, Config)),
    Links = lists:append(
        matches(guide(), ~"\\]\\(([^)\\s]+)\\)") ++ matches(guide(), ~"(?m)^\\[[^]]+\\]: (\\S+)$")
    ),
    [?_assertNotEqual([], Links)] ++
        [
            {binary_to_list(Link), ?_assert(leads_somewhere(Link, Extras))}
         || Link <- lists:usort(Links)
        ].

%% The reference shows only the pages of `extras`, so other files need their address on GitHub.
leads_somewhere(<<?ON_GITHUB, File/binary>>, _) ->
    filelib:is_regular(File);
leads_somewhere(<<"https://", _/binary>>, _) ->
    true;
leads_somewhere(<<"#", Anchor/binary>>, _) ->
    lists:member(Anchor, anchors(?GUIDE));
leads_somewhere(Link, Extras) ->
    [Name | Anchor] = binary:split(Link, ~"#"),
    File = binary_to_list(Name),
    lists:member(File, Extras) andalso filelib:is_regular(File) andalso
        Anchor -- anchors(File) =:= [].

%% GitHub and ExDoc make the address of a title in two ways. A link needs one that is the same.
anchors(File) ->
    [
        OnGitHub
     || [Title] <- matches(string:lowercase(read(File)), ~"(?m)^#{1,6} (.+)$"),
        OnGitHub <- [replace(replace(Title, ~"[^\\w\\s-]", ~""), ~"\\s", ~"-")],
        OnGitHub =:= replace(replace(Title, ~"\\W+", ~"-"), ~"^-|-$", ~"")
    ].

replace(Text, Pattern, New) ->
    re:replace(Text, Pattern, New, [global, unicode, {return, binary}]).

each_reference_has_an_address_test() ->
    Used = lists:usort(lists:append(matches(guide(), ~"\\]\\[([a-z][\\w-]*)\\]"))),
    Known = lists:append(matches(guide(), ~"(?m)^\\[([^]]+)\\]: ")),
    ?assertEqual(lists:sort(Known), Used).

%% The skill

the_skill_has_a_name_and_a_description_test() ->
    ?assertMatch(
        {match, _},
        re:run(
            read(?SKILL),
            ~"\\A---\nname: permit-erlang-migrate\ndescription: \\S.+\n---\n\n# "
        )
    ).

the_skill_says_what_to_search_for_test() ->
    Rows = lists:append(matches(read(?SKILL), ~"(?m)^ *\\| .+ \\| (ERL-\\S+) \\|$")),
    [{_, First, Last} | _] = ?SECTIONS,
    ?assertEqual([], [id(Number) || Number <- lists:seq(First, Last)] -- Rows).

%% Nothing reports code that reads a field of a reply by its old name.
the_skill_searches_for_each_old_name_of_a_reply_test() ->
    [_, Table] = binary:split(entry(~"ERL-1-05"), ~"| --- | --- |\n"),
    Names = [
        Name
     || [Before] <- matches(Table, ~"(?m)^\\| (.+?) \\| "),
        Name <- in_code_marks(Before)
    ],
    ?assert(length(Names) > 5),
    Missing = [Name || Name <- Names, not has(read(?SKILL), <<"`<<\"", Name/binary, "\">>`">>)],
    ?assertEqual([], Missing).

the_skill_names_each_entry_test() ->
    Named = lists:usort(lists:append(matches(read(?SKILL), ~"(ERL-\\d-\\d\\d)"))),
    ?assertEqual(lists:sort(ids()), Named).

the_skill_and_the_guide_name_each_other_test() ->
    ?assert(has(read(?SKILL), <<"]: ", ?ON_GITHUB, "MIGRATION.md">>)),
    ?assert(has(guide(), <<"]: ", ?ON_GITHUB, ?SKILL>>)).

%% Helpers

guide() ->
    read(?GUIDE).

read(File) ->
    {ok, Text} = file:read_file(File),
    Text.

has(Text, Part) ->
    binary:match(Text, Part) =/= nomatch.

atom(Text) -> binary_to_atom(Text).

text(Name) -> atom_to_binary(Name).

line({_, Line, _}) ->
    lists:concat([?GUIDE, ":", Line]).

matches(Text, Pattern) ->
    case re:run(Text, Pattern, [global, unicode, {capture, all_but_first, binary}]) of
        {match, Found} -> Found;
        nomatch -> []
    end.

%% The blocks of code, each with the line that stands before it, such as `Before:`.
blocks() ->
    Lines = binary:split(guide(), ~"\n", [global]),
    [
        {lists:nth(Line - 3, Lines), Block}
     || {_, Line, _} = Block <- permitio_markdown:blocks(guide())
    ].

%% Loads the code of a block. Each function of the SDK that it calls must be there.
with_code(Block, Fun) ->
    {ok, #{module := Module, beam := Beam, needs := Needs, calls := Calls}} =
        permitio_markdown:compile(Block),
    ?assertEqual([], wrong(Calls)),
    {module, Module} = code:load_binary(Module, "page", Beam),
    try
        Fun(Module, Needs)
    after
        true = code:delete(Module),
        code:purge(Module)
    end.

%% A client without options finds this server and a made-up key in the environment.
with_server(Fun) ->
    {Stub, Url} = permitio_stub:start(),
    ok = permitio_stub:plan(Stub, permitio_replies:plan()),
    Variables = [
        {"PERMIT_API_KEY", "permit_key_FAKEFAKEFAKE"},
        {"PERMIT_API_URL", binary_to_list(Url)},
        {"PERMIT_PDP_URL", binary_to_list(Url)}
    ],
    Before = [{Name, os:getenv(Name)} || {Name, _} <- Variables],
    try
        lists:foreach(fun set/1, Variables),
        Fun()
    after
        lists:foreach(fun set/1, Before),
        permitio_stub:stop(Stub)
    end.

set({Name, false}) -> os:unsetenv(Name);
set({Name, Value}) -> os:putenv(Name, Value).
