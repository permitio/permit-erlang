-module(permitio_replies).
-moduledoc false.
%% Answers every request that the SDK can send with the reply of a wire case, so that the examples
%% and the code in the docs can run. Every permission check is allowed.

-export([plan/0, without_errors/1]).

%% Runs code of the docs or an example. With this plan every call can succeed, so an error of the
%% SDK is a mistake in the code. The code can handle the error, so its result does not show it.
-spec without_errors(fun(() -> Result)) -> Result.
without_errors(Code) ->
    {module, _} = code:ensure_loaded(permitio_error),
    %% Every error map is made here.
    New = {permitio_error, new, 3},
    1 = erlang:trace_pattern(New, true, [call_count]),
    try
        Result = Code(),
        case erlang:trace_info(New, call_count) of
            {call_count, 0} -> Result;
            {call_count, Count} -> error({errors_of_the_sdk, Count})
        end
    after
        1 = erlang:trace_pattern(New, false, [call_count])
    end.

%% A plan for `permitio_stub:plan/2` and `permitio_fixture:run/2`.
-spec plan() -> fun((permitio_stub:request()) -> permitio_stub:step()).
plan() ->
    Routes = routes(),
    fun(#{method := Method, target := Target, body := Body}) ->
        [Path | _] = binary:split(Target, ~"?"),
        case find(Method, parts(Path), Routes) of
            [Reply | _] ->
                step(Path, Reply, Body);
            [] ->
                {reply, 404, #{message => <<"no operation has ", Method/binary, " ", Path/binary>>}}
        end
    end.

%% The method, the parts of the path and the reply of each operation. A route with more fixed parts
%% comes first, so `/users/bulk` is not a user with the key `bulk`.
routes() ->
    #{~"operations" := Operations} = read("api-specs/ir.json"),
    Replies =
        #{
            Id => Reply
         || File <- filelib:wildcard("api-specs/conformance/*.json"),
            #{~"id" := Id, ~"reply" := #{} = Reply} <- map_get(~"cases", read(File))
        },
    Routes = [
        {Method, parts(Path), map_get(<<Service/binary, ".", Name/binary, "/all">>, Replies)}
     || #{
            ~"service" := Service,
            ~"method" := Name,
            ~"http_method" := Method,
            ~"path" := OfApi,
            ~"container_path" := OfPdp
        } <- Operations,
        Path <- [OfApi, OfPdp],
        Path =/= null
    ],
    [Route || {_, Route} <- lists:sort([{open_parts(Route), Route} || Route <- Routes])].

read(File) ->
    {ok, Text} = file:read_file(File),
    json:decode(Text).

parts(Path) ->
    binary:split(Path, ~"/", [global]).

open_parts({_, Parts, _}) ->
    length([Part || <<"{", _/binary>> = Part <- Parts]).

find(Method, Parts, Routes) ->
    [Reply || {Known, Template, Reply} <- Routes, Known =:= Method, matches(Template, Parts)].

matches([<<"{", _/binary>> | Template], [Part | Parts]) ->
    Part =/= ~"" andalso matches(Template, Parts);
matches([Part | Template], [Part | Parts]) ->
    matches(Template, Parts);
matches(Template, Parts) ->
    Template =:= [] andalso Parts =:= [].

step(~"/allowed", _, _) ->
    {reply, 200, #{allow => true}};
step(~"/allowed_url", _, _) ->
    {reply, 200, #{allow => true}};
step(~"/allowed/bulk", _, Body) ->
    {reply, 200, #{allow => [#{allow => true} || _ <- json:decode(Body)]}};
step(~"/access/v1/evaluation", _, _) ->
    {reply, 200, #{decision => true}};
step(~"/access/v1/evaluations", _, Body) ->
    #{~"evaluations" := Evaluations} = json:decode(Body),
    {reply, 200, #{evaluations => [#{decision => true} || _ <- Evaluations]}};
step(_, #{~"status" := Status, ~"body" := Body}, _) ->
    {reply, Status, value(Body)};
step(_, #{~"status" := Status}, _) ->
    {reply, Status, [], ~""}.

%% The only mark that these replies have.
value(#{~"$int" := Digits}) -> binary_to_integer(Digits);
value(#{} = Map) -> #{Name => value(Value) || Name := Value <- Map};
value(List) when is_list(List) -> [value(Value) || Value <- List];
value(Value) -> Value.
