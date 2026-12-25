-module(permitio_markdown_tests).
-moduledoc false.
-include_lib("eunit/include/eunit.hrl").

finds_the_blocks_of_a_page_test() ->
    Page =
        ~"""
        # Title

        ```erlang
        a(),
          b().
        ```

        Text with `code` and ```three marks``` in it.

        1. A step

           ```sh
           make
             all
           ```

        ```
        ```

        ````markdown
        ```erlang
        inside
        ```
        ````
        """,
    ?assertEqual(
        [
            {~"erlang", 4, ~"a(),\n  b().\n"},
            {~"sh", 13, ~"make\n  all\n"},
            {~"", 18, ~""},
            {~"markdown", 21, ~"```erlang\ninside\n```\n"}
        ],
        permitio_markdown:blocks(Page)
    ).

a_block_needs_an_end_test() ->
    ?assertError({code_block_without_an_end, 2}, permitio_markdown:blocks(~"\n```erlang\na().\n")).

compiles_a_module_test() ->
    Code =
        ~"""
        -module(my_app).
        -export([add/1]).
        -define(ONE, 1).
        add(Value) -> lists:sum([Value, ?ONE]).
        """,
    {ok, #{module := my_app, needs := [], calls := Calls, beam := Beam}} = compile(Code),
    ?assert(lists:member({lists, sum, 1}, Calls)),
    ?assertEqual(3, call(my_app, Beam, add, [2])).

compiles_a_part_of_a_module_test() ->
    Code =
        ~"""
        -type key() :: binary().

        -spec init(key()) -> {ok, key()} | later.
        init(~"") -> later();
        init(Key) -> {ok, Key}.
        """,
    {ok, #{module := Module, needs := [], beam := Beam}} = compile(Code),
    ?assertEqual({ok, ~"a"}, call(Module, Beam, init, [~"a"])),
    ?assertEqual(ok, call(Module, Beam, init, [~""])).

compiles_expressions_test_() ->
    [
        {Title, fun() ->
            {ok, #{module := Module, needs := Names, beam := Beam}} = compile(Code),
            ?assertEqual([Name || {Name, _} <- Given], Names),
            Values = [Value || {_, Value} <- Given],
            ?assertEqual(Expected, call(Module, Beam, run, Values))
        end}
     || {Title, Code, Given, Expected} <- [
            {"one", ~"1 + 1.", [], 2},
            {"without an end", ~"1 + 1", [], 2},
            {"with a comma and a comment at the end", ~"1 + 1,  % two.\n\n", [], 2},
            {"several with dots, as in a shell", ~"A = 1.\nB = A + 1. % two\n{A, B}.", [], {1, 2}},
            {"variables that the reader has", ~"{Key, Id, Key}", [{'Id', 1}, {'Key', 2}],
                {2, 1, 2}},
            {"functions of the reader", ~"[serve(), report(1, a)]", [], [ok, ok]},
            {"both", ~"{serve(Key), Key}", [{'Key', 1}], {ok, 1}},
            {"a text of several lines", ~"X = \"\"\"\n  a. b\n  \"\"\",\n{~\"c\", X}.", [], {
                ~"c", "a. b"
            }},
            {"a case and a macro",
                ~"case Answer of\n    true -> ?LOG_DEBUG(~\"yes\"), 1;\n    false -> 2\nend.",
                [{'Answer', true}], 1},
            {"a function without a name", ~"fun(X) -> X end(3)", [], 3}
        ]
    ].

names_the_line_of_a_mistake_test_() ->
    [
        {Title, fun() ->
            {error, [Error]} = permitio_markdown:compile({~"erlang", 11, Code}),
            ?assertEqual({Expected, Error}, {binary:part(Error, 0, byte_size(Expected)), Error})
        end}
     || {Title, Code, Expected} <- [
            {"in an expression", ~"a(),\nb(,\nc()", ~"line 12: syntax error before: "},
            {"in a text", ~"a(),\nb(\"c)", ~"line 12: "},
            {"in a function", ~"a() ->\n    ok.\nb() ->\n    [ok.",
                ~"line 14: syntax error before: "},
            {"in a module", ~"-module(a).\n-export([b/0]).", ~"line 12: function b/0 undefined"}
        ]
    ].

%% Helpers

compile(Code) ->
    permitio_markdown:compile({~"erlang", 1, Code}).

call(Module, Beam, Function, Arguments) ->
    {module, Module} = code:load_binary(Module, "page", Beam),
    try
        apply(Module, Function, Arguments)
    after
        true = code:delete(Module),
        code:purge(Module)
    end.
