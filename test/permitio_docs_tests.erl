-module(permitio_docs_tests).
-moduledoc false.
%% Runs the code of the README, of the pages in docs and of the docs in src, and compares the tables
%% of the pages with the SDK. permitio_examples_tests has docs/adding-operations.md.
-include_lib("eunit/include/eunit.hrl").

-define(PAGES, ["README.md", "CHANGELOG.md", "docs/decisions.md", "docs/http-client.md"]).
-define(ON_GITHUB, "https://github.com/permitio/permit-erlang/blob/main/").

%% Code

%% A server answers with the replies of the wire cases, and allows every check.
code_runs_test_() ->
    [
        {title(Page, Line), {spawn, {timeout, 30, fun() -> run(Block) end}}}
     || Page <- ?PAGES ++ filelib:wildcard("src/*.erl"),
        {~"erlang", Line, _} = Block <- blocks(Page)
    ].

%% An editor and the reference show these calls most often.
the_most_used_functions_have_an_example_test_() ->
    [
        {
            lists:concat([Module, ":", Name, "/", Arity]),
            ?_assertMatch([_ | _], permitio_markdown:blocks(doc(Module, Name, Arity)))
        }
     || {Module, Name, Arity} <- [
            {permitio, start_link, 1},
            {permitio, check, 4},
            {permitio, bulk_check, 2},
            {permitio_users, sync, 2},
            {permitio_users, assign_role, 3},
            {permitio_users, list, 2},
            {permitio_users, all, 2}
        ]
    ].

%% From the file, because a module that is loaded for the coverage has no docs.
doc(Module, Name, Arity) ->
    Beam = filename:join([code:lib_dir(permitio), "ebin", Module]),
    {ok, {Module, [{_, Chunk}]}} = beam_lib:chunks(Beam, ["Docs"]),
    {docs_v1, _, _, _, _, _, Docs} = binary_to_term(Chunk),
    {_, _, _, #{~"en" := Text}, _} = lists:keyfind({function, Name, Arity}, 1, Docs),
    Text.

run({Info, Line, Code}) ->
    permitio_files:with(#{"my-ca.pem" => certificate()}, fun(Folder) ->
        Path = unicode:characters_to_binary(Folder),
        Here = {Info, Line, binary:replace(Code, ~"/etc/ssl", Path)},
        with_code(Here, fun(#{module := Module, needs := Needs}) ->
            with_server(plan(), fun() ->
                %% A proxy needs the real address. No request is sent when a client starts.
                [os:unsetenv("PERMIT_API_URL") || has(Code, ~"https://pdp.example.com")],
                [
                    {ok, _} = permitio:start_link(#{
                        name => my_permit, facts_via_pdp => has(Code, ~"permitio:wait_for_sync(")
                    })
                 || not has(Code, ~"name => my_permit")
                ],
                permitio_replies:without_errors(fun() ->
                    call(Module, Module:module_info(exports), Needs)
                end)
            end)
        end)
    end).

%% In the wire cases, a login is refused and a task never ends.
plan() ->
    Plan = permitio_replies:plan(),
    fun
        (#{target := ~"/v2/auth/elements_login_as"}) ->
            Url = ~"https://example.com",
            {reply, 200, #{redirect_url => Url, element_bearer_token => ~"made-up"}};
        (Request) ->
            case Plan(Request) of
                {reply, Status, #{~"task_id" := _} = Task} ->
                    {reply, Status, Task#{~"status" := ~"success"}};
                Reply ->
                    Reply
            end
    end.

certificate() ->
    #{cert := Certificate} = public_key:pkix_test_root_cert("Docs", [{digest, sha256}]),
    public_key:pem_encode([{'Certificate', Certificate, not_encrypted}]).

has(Code, Text) ->
    binary:match(Code, Text) =/= nomatch.

%% Expressions are the function `run`. The other code only has functions, and is called here.
call(my_app_sup, _, _) ->
    {ok, Supervisor} = my_app_sup:start_link(),
    ?assertEqual({ok, true}, permitio:check(my_permit, ~"alice", ~"read", ~"document")),
    gen_server:stop(Supervisor);
call(report_access, _, _) ->
    ?assert(report_access:may_read(~"alice", ~"report-7"));
call(Module, Exports, Needs) ->
    Own = [Name || {Name, _} <- Exports, lists:member(Name, [each_page, init, copy])],
    case Own of
        [each_page] ->
            ?assertEqual(ok, Module:each_page(permitio_users:all(my_permit)));
        [init] ->
            {ok, {_, [Child]}} = Module:init([]),
            ?assertMatch(#{id := my_permit}, Child);
        [copy] ->
            Copy = #{target_environment => #{existing => ~"dev"}},
            ?assertMatch({ok, #{key := _}}, Module:copy(my_permit, Copy));
        [] ->
            apply(Module, run, [value(Name) || Name <- Needs])
    end,
    permitio:stop(my_permit).

%% The variables that the reader has.
value('Client') -> my_permit;
value('UserId') -> ~"alice";
value('Email') -> undefined;
value('Ip') -> ~"203.0.113.7";
value('Alice') -> #{type => ~"user", id => ~"alice"};
value('Invoices') -> [#{id => ~"invoice-1"}];
value('Iterator') -> permitio_users:all(my_permit);
%% An API key, the key of a user, the ID of an invite, or the token of a proxy config.
value(Name) when Name =:= 'Key'; Name =:= 'Id'; Name =:= 'Token' -> ~"made-up".

access_needs_an_answer_of_the_pdp_test_() ->
    [Block] = [
        Block
     || {~"erlang", _, Code} = Block <- blocks("README.md"), has(Code, ~"-module(report_access)")
    ],
    [
        {Title,
            {spawn, fun() ->
                #{level := Level} = logger:get_primary_config(),
                ok = logger:set_primary_config(level, none),
                try
                    with_code(Block, fun(_) ->
                        with_server([Reply], fun() ->
                            Options = #{name => my_permit, max_retries => 0},
                            {ok, _} = permitio:start_link(Options),
                            ?assertEqual(Expected, report_access:may_read(~"alice", ~"report-7")),
                            permitio:stop(my_permit)
                        end)
                    end)
                after
                    ok = logger:set_primary_config(level, Level)
                end
            end}}
     || {Title, Reply, Expected} <- [
            {"allowed", {reply, 200, #{allow => true}}, true},
            {"denied", {reply, 200, #{allow => false}}, false},
            {"no decision", {reply, 200, #{}}, false},
            {"a failure", {reply, 500, #{}}, false},
            {"no reply", drop, false}
        ]
    ].

%% There is no Elixir here, so this finds only names that are wrong.
elixir_code_calls_functions_that_are_there_test_() ->
    Pattern = ~":(permitio\\w*)\\.(\\w+)\\(",
    Calls = [
        {title(Page, Line), Module, Name}
     || Page <- ?PAGES,
        {~"elixir", Line, Code} <- blocks(Page),
        [Module, Name] <- matches(Code, Pattern)
    ],
    [
        ?_assertNotEqual([], Calls),
        [
            {Title, ?_assert(lists:keymember(Name, 1, (atom(Module)):module_info(exports)))}
         || {Title, Module, Text} <- Calls, Name <- [atom(Text)]
        ]
    ].

%% Links

links_lead_somewhere_test_() ->
    {ok, Config} = file:consult("rebar.config"),
    Extras = proplists:get_value(extras, proplists:get_value(ex_doc, Config)),
    [
        {Page ++ " " ++ binary_to_list(Link), ?_assert(leads_somewhere(Page, Link, Extras))}
     || Page <- ["MIGRATION.md" | ?PAGES], Link <- links(read(Page))
    ].

links(Text) ->
    lists:append([
        lists:append(matches(Text, Pattern))
     || Pattern <- [~"\\]\\(([^)\\s]+)\\)", ~"(?m)^\\[[^]]+\\]: (\\S+)$"]
    ]).

%% The reference shows only the pages of `extras`, so other files need their address on GitHub.
leads_somewhere(_, <<?ON_GITHUB, File/binary>>, _) ->
    [Name | _] = binary:split(File, ~"#"),
    filelib:is_regular(Name);
leads_somewhere(_, <<"https://", _/binary>>, _) ->
    true;
leads_somewhere(Page, <<"#", Anchor/binary>>, _) ->
    lists:member(Anchor, anchors(Page));
leads_somewhere(Page, Link, Extras) ->
    [Name | Anchor] = binary:split(Link, ~"#"),
    Target = filename:join(filename:dirname(Page), binary_to_list(Name)),
    File = string:replace(string:prefix(Target, "./"), "docs/../", ""),
    Path = lists:flatten(File),
    lists:member(Path, Extras) andalso filelib:is_regular(Path) andalso
        Anchor -- anchors(Path) =:= [].

%% As GitHub and ExDoc make them.
anchors(Page) ->
    [
        re:replace(re:replace(string:lowercase(Title), "[^\\w\\s-]", "", [global]), "\\s", "-", [
            global, {return, binary}
        ])
     || [Title] <- matches(read(Page), ~"(?m)^#{1,6} (.+)$")
    ].

each_reference_has_an_address_test_() ->
    [
        {Page, ?_assertEqual([], Used -- Known)}
     || Page <- ?PAGES,
        Text <- [read(Page)],
        Used <- [lists:usort(lists:append(matches(Text, ~"\\]\\[([a-z][\\w-]*)\\]")))],
        Known <- [lists:append(matches(Text, ~"(?m)^\\[([^]]+)\\]: "))]
    ].

%% Tables

the_settings_are_complete_test() ->
    {type, _, map, Fields} = type(options),
    Options = [atom_to_binary(Name) || {type, _, _, [{atom, _, Name}, _]} <- Fields],
    ?assertEqual(lists:sort(Options), words(~"## Settings", 1)).

the_kinds_of_errors_are_complete_test() ->
    {type, _, union, Kinds} = type(error_kind),
    ?assertEqual(
        lists:sort([atom_to_binary(Kind) || {atom, _, Kind} <- Kinds]),
        words(~"## When a call fails", 1)
    ).

type(Name) ->
    {ok, Forms} = epp:parse_file("src/permitio.erl", []),
    [Type] = [Type || {attribute, _, type, {Known, Type, []}} <- Forms, Known =:= Name],
    Type.

the_hidden_fields_are_complete_test() ->
    {ok, Forms} = epp:parse_file("src/generated/permitio_model_specs.erl", []),
    [Clauses] = [Clauses || {function, _, model, 1, Clauses} <- Forms],
    Hidden = [
        atom_to_binary(Key)
     || {clause, _, [{atom, _, Model}], _, _} <- Clauses,
        {Direction, Fields} <- [permitio_model_specs:model(Model)],
        Direction =/= request,
        {Key, _, _, Flags} <- Fields,
        lists:member(secret, Flags) orelse lists:member(redacted, Flags)
    ],
    ?assertEqual(lists:usort(Hidden), words(~"### Hidden values", 2)).

each_service_has_a_link_to_its_example_test() ->
    #{~"operations" := Operations} = json:decode(read("api-specs/ir.json")),
    Services = lists:usort([Service || #{~"service" := Service} <- Operations]),
    Expected = [
        case Service of
            ~"permit" -> {~"permitio", ~"check"};
            ~"authZen" -> {~"permitio_authzen", ~"authzen"};
            _ -> {<<"permitio_", Name/binary>>, Name}
        end
     || Service <- Services,
        Name <- [string:lowercase(re:replace(Service, "[A-Z]", "_&", [global, {return, binary}]))]
    ],
    Link = [~"\\[`(\\w+)`\\]\\(", ?ON_GITHUB, ~"examples/(\\w+)_example\\.erl\\)"],
    Links = [list_to_tuple(Found) || Found <- matches(section(~"## Examples"), Link)],
    ?assertEqual(lists:sort(Expected), lists:sort(Links)).

the_install_steps_have_the_major_version_test() ->
    {ok, [{application, permitio, Keys}]} = file:consult("src/permitio.app.src"),
    [Major | _] = string:split(proplists:get_value(vsn, Keys), "."),
    ?assertEqual(
        [[unicode:characters_to_binary(Major)] || _ <- [rebar3, mix]],
        matches(read("README.md"), ~"\\{:?permitio, \"~> (\\d+)\\.\\d+\"\\}")
    ).

%% The words in code marks that stand in one column of the tables of a section of the README.
words(Heading, Column) ->
    lists:usort([
        Word
     || <<"|", Line/binary>> <- binary:split(section(Heading), ~"\n", [global]),
        Cells <- [binary:split(Line, ~"|", [global])],
        [Word] <- matches(lists:nth(Column, Cells), ~"`(\\w+)`")
    ]).

%% Until the next heading.
section(Heading) ->
    [_, After] = binary:split(read("README.md"), [<<"\n", Heading/binary, "\n">>]),
    hd(binary:split(After, [~"\n## ", ~"\n### "])).

%% Helpers

title(Page, Line) ->
    lists:concat([Page, ":", Line]).

read(File) ->
    {ok, Text} = file:read_file(File),
    Text.

blocks(Page) ->
    permitio_markdown:blocks(read(Page)).

matches(Text, Pattern) ->
    case re:run(Text, Pattern, [global, {capture, all_but_first, binary}]) of
        {match, Found} -> Found;
        nomatch -> []
    end.

atom(Text) ->
    list_to_atom(binary_to_list(Text)).

%% Loads the code of a block. Each function of the SDK that it calls must be there.
with_code(Block, Fun) ->
    {ok, #{module := Module, beam := Beam, calls := Calls} = Compiled} =
        permitio_markdown:compile(Block),
    ?assertEqual(
        [],
        [
            Call
         || {Called, Name, Arity} = Call <- Calls,
            lists:prefix("permitio", atom_to_list(Called)),
            _ <- [code:ensure_loaded(Called)],
            not erlang:function_exported(Called, Name, Arity)
        ]
    ),
    {module, Module} = code:load_binary(Module, "page", Beam),
    try
        Fun(Compiled)
    after
        true = code:delete(Module),
        code:purge(Module)
    end.

%% A client without options finds this server and a made-up key in the environment.
with_server(Plan, Fun) ->
    {Stub, Url} = permitio_stub:start(),
    ok = permitio_stub:plan(Stub, Plan),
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
