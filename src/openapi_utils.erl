-module(openapi_utils).

-export([request/5, request/8, select_header_content_type/1, optional_params/2]).
-export_type([options/0, result/0, response_info/0]).

-type options() :: #{cfg => map(), params => map(), hackney_opts => list()}.
-type response_info() :: #{status := integer(), headers := list()}.
-type json_value() ::
    null
    | boolean()
    | number()
    | binary()
    | [json_value()]
    | #{binary() => json_value()}.
-type result() ::
    {ok, json_value(), response_info()}
    | {ok, hackney:conn()}
    | {error, term(), response_info()}
    | {error, term()}.

%% @doc Send one generated operation. Each path value represents a single segment.
-spec request(ctx:t(), atom(), [binary()], map(), options()) -> result().
request(Ctx, Method, Segments, Fields, Options) ->
    case lists:all(fun valid_segment/1, Segments) of
        false ->
            {error, invalid_path_segment};
        true ->
            Path = [uri_string:quote(Segment) || Segment <- Segments],
            Params = optional_params(
                maps:get(params, Fields, []), maps:get(params, Options, #{})
            ),
            Query = maps:get(query, Fields, []) ++ Params,
            Headers =
                case maps:is_key(body, Fields) of
                    true -> select_header_content_type([<<"application/json">>]);
                    false -> []
                end,
            Cfg = maps:get(cfg, Options, application:get_env(openapi, config, #{})),
            Opts = maps:get(hackney_opts, Options, []),
            request(Ctx, Method, Path, Query, Headers, maps:get(body, Fields, <<>>), Opts, Cfg)
    end.

valid_segment(Value) ->
    is_binary(Value) andalso Value =/= <<>> andalso Value =/= <<".">> andalso
        Value =/= <<"..">>.

%% @doc Send a request with an already escaped path and explicit transport configuration.
-spec request(ctx:t(), atom(), binary() | list(), list(), list(), term(), list(), map()) ->
    result().
request(_Ctx, Method, Path, Query, Headers, Body, Opts, Cfg) ->
    Host = maps:get(host, Cfg, <<"https://api.permit.io">>),
    Url = hackney_url:make_url(Host, Path, Query),
    Data =
        case is_json(Headers) of
            true -> jsx:encode(Body);
            false -> Body
        end,
    Options = Opts ++ maps:get(hackney_opts, Cfg, []),
    case hackney:request(Method, Url, auth_headers(Cfg, Headers), Data, Options) of
        {ok, Status, ResponseHeaders, ResponseBody} ->
            response(Status, ResponseHeaders, ResponseBody);
        {ok, Status, ResponseHeaders} ->
            response(Status, ResponseHeaders, <<>>);
        {ok, Connection} ->
            {ok, Connection};
        {error, Reason} ->
            {error, Reason}
    end.

response(Status, Headers, Body) ->
    Info = #{status => Status, headers => Headers},
    Tag =
        case Status >= 200 andalso Status < 300 of
            true -> ok;
            false -> error
        end,
    case Body =/= <<>> andalso is_json(Headers) of
        false ->
            {Tag, Body, Info};
        true ->
            %% Never intern server-controlled keys in the VM's permanent atom table.
            try jsx:decode(Body, [return_maps, strict]) of
                Json -> {Tag, Json, Info}
            catch
                error:badarg -> {error, invalid_json, Info}
            end
    end.

is_json(Headers) ->
    lists:any(
        fun({Name, Value}) ->
            string:lowercase(Name) =:= <<"content-type">> andalso
                json_media_type(hd(binary:split(Value, <<";">>)))
        end,
        Headers
    ).

json_media_type(MediaType) ->
    Type = string:lowercase(string:trim(MediaType)),
    Type =:= <<"application/json">> orelse lists:suffix("+json", binary_to_list(Type)).

-spec optional_params([atom()], map()) -> list().
optional_params(Keys, Params) ->
    [
        {Key, Value}
     || Key <- Keys,
        maps:is_key(Key, Params),
        Value <- query_values(maps:get(Key, Params))
    ].

%% OpenAPI form arrays use one key per value. Keep Erlang character lists as scalar strings.
query_values([First | _] = Values) when is_binary(First) -> Values;
query_values(Value) -> [Value].

-spec select_header_content_type([binary()]) -> list().
select_header_content_type([]) ->
    [];
select_header_content_type([First | _] = ContentTypes) ->
    case
        lists:member(<<"application/json">>, ContentTypes) orelse
            lists:member(<<"*/*">>, ContentTypes)
    of
        true -> [{<<"Content-Type">>, <<"application/json">>}];
        false -> [{<<"Content-Type">>, First}]
    end.

auth_headers(#{auth := #{'HTTPBearer' := Token}} = Cfg, Headers) ->
    Key = <<"Authorization">>,
    Prefixes = maps:get(api_key_prefix, Cfg, #{}),
    Value =
        case maps:get(Key, Prefixes, undefined) of
            undefined -> Token;
            Prefix -> <<Prefix/binary, " ", Token/binary>>
        end,
    [{Key, Value} | Headers];
auth_headers(_, Headers) ->
    Headers.
