-module(permitio_first_failure_tests).
-moduledoc false.
-include_lib("eunit/include/eunit.hrl").

reports_test_() ->
    [
        {"a run without a failure goes on", ?_assertEqual([], reports([fun ok/0, fun ok/0]))},
        {"a failed assertion",
            ?_assertMatch([{match, _}], [
                re:run(Text, "a name.*assertEqual.*expected.*1.*value.*2", [dotall])
             || Text <- reports([fun ok/0, {"a name", ?_assertEqual(1, two())}])
            ])},
        {"a test without its module", ?_assertMatch([_ | _], reports({no_such_module, a_test}))},
        {"a setup that fails",
            ?_assertMatch([{match, _} | _], [
                re:run(Text, "context setup failed.*no_server", [dotall])
             || Text <- reports({setup, fun() -> error(no_server) end, fun ok/0})
            ])},
        {"a test that takes too long",
            ?_assertMatch([{match, _} | _], [
                re:run(Text, "timeout")
             || Text <- reports({timeout, 0.01, fun() -> timer:sleep(5_000) end})
            ])}
    ].

ok() -> ok.

two() -> binary_to_integer(~"2").

%% What the listener reports about these tests. The run itself goes on here.
reports(Tests) ->
    Me = self(),
    Run = make_ref(),
    Report = fun(Text) -> Me ! {Run, unicode:characters_to_binary(Text)} end,
    _ = eunit:test(Tests, [no_tty, {report, {permitio_first_failure, [{stop, Report}]}}]),
    received(Run).

received(Run) ->
    receive
        {Run, Text} -> [Text | received(Run)]
    after 0 -> []
    end.
