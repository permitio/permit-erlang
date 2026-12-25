-module(permitio_markdown).
-moduledoc false.
%% Takes the code blocks out of a page, and compiles the Erlang ones, so that the code in the docs
%% is right.

-export([blocks/1, compile/1]).
-export_type([block/0, compiled/0]).

%% What stands behind the opening fence, such as `erlang`, the number of the first line of the code,
%% and the code.
-type block() :: {Info :: binary(), Line :: pos_integer(), Code :: binary()}.
-type compiled() :: #{
    module := module(),
    beam := binary(),
    %% The variables that the code uses and does not set. They are the arguments of `run`.
    needs := [atom()],
    %% The functions of other modules that the code names.
    calls := [mfa()]
}.

-define(HEAD, "-module(permitio_page). -include_lib(\"kernel/include/logger.hrl\"). ").
%% The first line of a function or an attribute, and not of an expression.
-define(FORM, "^(-[a-z]|(?!fun\\b)[a-z]\\w*\\(.*\\)( when .*)? ->)").

-spec blocks(Page :: binary()) -> [block()].
blocks(Page) ->
    outside(lists:enumerate(binary:split(Page, ~"\n", [global]))).

outside([]) ->
    [];
outside([{Number, Line} | Rest]) ->
    case re:run(Line, ~"^( *)(`{3,})([^`]*)$", [{capture, all_but_first, binary}]) of
        {match, [Indent, Fence, Info]} ->
            {Code, After} = inside(Rest, {Number, byte_size(Indent), Fence}, []),
            [{string:trim(Info), Number + 1, Code} | outside(After)];
        nomatch ->
            outside(Rest)
    end.

inside([], {Number, _, _}, _) ->
    error({code_block_without_an_end, Number});
inside([{_, Line} | Rest], {_, Indent, Fence} = Start, Found) ->
    case string:trim(Line) of
        Fence -> {iolist_to_binary(lists:reverse(Found)), Rest};
        _ -> inside(Rest, Start, [[without_indent(Line, Indent), $\n] | Found])
    end.

without_indent(<<" ", Line/binary>>, Indent) when Indent > 0 -> without_indent(Line, Indent - 1);
without_indent(Line, _) -> Line.

%% The code is a whole module, some functions and types of one, or expressions. Expressions become
%% the function `run`, whose arguments are the variables that they need. A function that the code
%% calls and does not have is one of the reader, and returns `ok`. The errors have the lines of the
%% page.
-spec compile(block()) -> {ok, compiled()} | {error, [binary()]}.
compile({_, Line, Code}) ->
    Compiled =
        case {re:run(Code, "^-module\\(", [multiline]), re:run(Code, ?FORM, [multiline])} of
            {{match, _}, _} -> compile_text(Code, [], []);
            {nomatch, {match, _}} -> compile_part([?HEAD, "-compile([export_all]). ", Code]);
            {nomatch, nomatch} -> compile_expressions(Code)
        end,
    case Compiled of
        {ok, _} -> Compiled;
        {error, Errors} -> {error, [text(Error, Line) || Error <- Errors]}
    end.

compile_part(Text) ->
    case compile_text(Text, [], []) of
        {error, Errors} -> compile_text(Text, functions(Errors), []);
        Compiled -> Compiled
    end.

compile_expressions(Code) ->
    case erl_scan:string(unicode:characters_to_list(Code), {1, 1}, [return, text]) of
        {ok, Tokens, _} -> compile_run(sequence(Tokens), []);
        {error, Error, _} -> {error, [Error]}
    end.

compile_run(Text, Needs) ->
    Arity = integer_to_list(length(Needs)),
    Arguments = lists:join(", ", [atom_to_list(Name) || Name <- Needs]),
    Run = [?HEAD, "-export([run/", Arity, "]). run(", Arguments, ") -> ", Text, "."],
    case compile_text(Run, [], Needs) of
        {error, Errors} when Needs =:= [] ->
            case named(unbound_var, Errors) of
                [] -> compile_text(Run, functions(Errors), []);
                Unbound -> compile_run(Text, Unbound)
            end;
        {error, Errors} ->
            compile_text(Run, functions(Errors), Needs);
        Compiled ->
            Compiled
    end.

%% A dot between expressions becomes a comma, and what ends the last one goes.
sequence(Tokens) ->
    IsEnd = fun(Token) -> lists:member(element(1, Token), [white_space, comment, ',', dot]) end,
    [
        case {element(1, Token), erl_scan:text(Token)} of
            {dot, [$. | Space]} -> [$, | Space];
            %% The empty end of a sigil.
            {_, undefined} -> "";
            {_, Text} -> Text
        end
     || Token <- lists:reverse(lists:dropwhile(IsEnd, lists:reverse(Tokens)))
    ].

functions(Errors) ->
    [
        [atom_to_list(Name), "(", lists:join(", ", lists:duplicate(Arity, "_")), ") -> ok.\n"]
     || {Name, Arity} <- named(undefined_function, Errors)
    ].

%% OTP 28 and later add a guess to these errors.
named(What, Errors) ->
    lists:usort([
        element(2, Problem)
     || {_, erl_lint, Problem} <- Errors, is_tuple(Problem), element(1, Problem) =:= What
    ]).

compile_text(Text, Functions, Needs) ->
    Source = unicode:characters_to_binary([Text, $\n | Functions]),
    Options = [binary, return_errors, nowarn_export_all],
    permitio_files:with(#{"page.erl" => Source}, fun(Folder) ->
        case compile:file(filename:join(Folder, "page"), Options) of
            {ok, Module, Beam} ->
                {ok, {Module, [{imports, Calls}]}} = beam_lib:chunks(Beam, [imports]),
                {ok, #{module => Module, beam => Beam, needs => Needs, calls => Calls}};
            {error, Errors, _} ->
                {error, lists:append([InFile || {_, InFile} <- Errors])}
        end
    end).

text({Location, Module, Problem}, First) ->
    Line =
        case Location of
            none -> First;
            _ -> First + erl_anno:line(Location) - 1
        end,
    unicode:characters_to_binary(
        io_lib:format("line ~b: ~ts", [Line, Module:format_error(Problem)])
    ).
