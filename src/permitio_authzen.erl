-module(permitio_authzen).
-moduledoc """
The AuthZEN Authorization API of the PDP, for an application that already uses its terms.

`permitio:check/4` and the other checks of `m:permitio` ask the same PDP.

```erlang
Alice = #{type => ~"user", id => ~"alice"},
Report = #{type => ~"document", id => ~"report-7", tenant => ~"acme"},
Evaluation = #{subject => Alice, action => ~"read", resource => Report},
case permitio_authzen:evaluation(my_permit, Evaluation) of
    {ok, #{decision := true}} -> serve();
    {ok, #{decision := false}} -> forbidden();
    {error, #{message := Message}} -> ?LOG_ERROR(~"no decision: ~ts", [Message]), forbidden()
end.
```

Every request sends the context of the client. None sends its default tenant, so name the tenant in
the resource.

The searches read every page and return all results. One time limit covers all pages.
""".

-export([metadata/1, evaluation/2, evaluations/2]).
-export([search_subjects/4, search_subjects/5, search_resources/4, search_resources/5]).
-export([search_actions/3, search_actions/4]).
-export_type([subject/0, resource/0, evaluation/0, decision/0, found/0, metadata/0]).

-doc """
Who acts, such as `#{type => ~"user", id => ~"alice"}`. For Permit it is a user.

- `type`: the type of the subject, such as `~"user"`.
- `id`: the key of the user in Permit. It can be a hidden value of a reply.
- `properties`: the PDP reads `email`, `first_name` and `last_name` as those of the user, and only
  your own policy code can read them. To change the email that attribute-based rules read, update
  the user in Permit. The other properties count as the attributes of the user, for this call only.
""".
-type subject() :: #{
    type := binary(),
    id := permitio:text(),
    properties => map() | permitio:hidden(map())
}.

-doc """
One object, or a whole type.

- `type`: the key of the resource type, such as `~"document"`, without a colon.
- `id`: the key of the object. Without it, the question is about the whole type.
- `tenant`: the key of the tenant. Name it: without it, the PDP container ignores the roles that the
  subject has in a tenant, and the cloud PDP decides in the tenant `default`.
- `properties`: count as the attributes of the object, for this call only. They cannot have the name
  `tenant`, because the PDP would take it for the tenant.
""".
-type resource() :: #{
    type := binary(),
    id => binary(),
    tenant => binary(),
    properties => map() | permitio:hidden(map())
}.

-doc """
One question: may this subject do this action on this resource?

- `subject`: who acts.
- `action`: the key of the action, such as `~"read"`.
- `resource`: what the subject acts on.
- `context`: what the policy can read, merged with the one of the client.
""".
-type evaluation() :: #{
    subject := subject(),
    action := binary(),
    resource := resource(),
    context => map()
}.

-doc """
The answer to one question.

- `decision`: `true` if the PDP allows the action, and `false` if it denies it.
- `context`: what the PDP adds to the decision, such as the reason, or `null`. It can change with
  the version of the PDP, so do not decide by it.
""".
-type decision() :: #{decision := boolean(), context := permitio:hidden(map()) | null}.

-doc """
A subject or an object that a search found. It works as a `t:subject/0` or a `t:resource/0`.

- `type`: the type of the subject, or the key of the resource type.
- `id`: the key of the user or of the object.
- `properties`: the attributes that the PDP knows.
""".
-type found() :: #{type := binary(), id := binary(), properties := permitio:hidden(map())}.

-doc """
The addresses of the API, as the PDP writes them. Behind a proxy they can have another scheme or
host than the option `pdp_url` of the client, which sends nothing to them.

- `policy_decision_point`: the base URL of the PDP, with which the other URLs start.
- `access_evaluation_endpoint`: the URL for one decision, as `evaluation/2` asks for it.
- `access_evaluations_endpoint`: the URL for several decisions, as `evaluations/2` asks for them.
- `search_subject_endpoint`: the URL that lists the subjects who may do an action on a resource.
- `search_resource_endpoint`: the URL that lists the resources on which a subject has a role.
- `search_action_endpoint`: the URL that lists what a subject may do on a resource.
""".
-type metadata() :: #{
    policy_decision_point := binary(),
    access_evaluation_endpoint := binary(),
    access_evaluations_endpoint := binary(),
    search_subject_endpoint := binary(),
    search_resource_endpoint := binary(),
    search_action_endpoint := binary()
}.

-doc "Returns the addresses of the API. The cloud PDP answers this without checking the API key.".
-spec metadata(permitio:client()) -> {ok, metadata()} | {error, permitio:error()}.
metadata(Client) ->
    permitio_call:run(Client, #{
        operation => ~"authzen_metadata",
        method => get,
        path => ~"/.well-known/authzen-configuration",
        server => pdp,
        reply => fun(Json, _) -> read_metadata(Json) end
    }).

-doc """
Returns whether a subject may do an action on a resource.

`{ok, #{decision := false}}` always means that the PDP denied it. Every failure is an error.
""".
-spec evaluation(permitio:client(), evaluation()) ->
    {ok, decision()} | {error, permitio:error()}.
evaluation(Client, Evaluation) ->
    ask(Client, ~"authzen_evaluation", ~"/access/v1/evaluation", #{
        body => fun(Settings) -> question(Settings, Evaluation, ~"evaluation") end,
        secrets => fun(_) -> hidden_ids([Evaluation]) end,
        reply => fun(Json, _) -> read_decision(Json, ~"") end
    }).

-doc """
Asks several questions with one request, and returns one decision for each, in the same order.

If one question is wrong, or one decision is missing in the reply, the whole call is an error. An
empty list gives `{ok, []}` without a request.
""".
-spec evaluations(permitio:client(), [evaluation()]) ->
    {ok, [decision()]} | {error, permitio:error()}.
evaluations(Client, []) ->
    permitio_call:nothing(Client, ~"authzen_evaluations", fun() -> ok end);
evaluations(Client, Evaluations) ->
    ask(Client, ~"authzen_evaluations", ~"/access/v1/evaluations", #{
        body => fun(Settings) ->
            ok = permitio_decisions:list(Evaluations, ~"the evaluations"),
            Read = fun(Evaluation, Path) -> question(Settings, Evaluation, Path) end,
            #{~"evaluations" => permitio_decisions:indexed(Read, Evaluations, ~"evaluations")}
        end,
        secrets => fun(_) -> hidden_ids(Evaluations) end,
        reply => fun(Json, _) -> read_decisions(Json, length(Evaluations)) end
    }).

-doc """
Returns the subjects who may do an action on a resource.

`SubjectType` is the type of the subjects, such as `~"user"`. The PDP finds users, whatever the type
is, and nobody for a resource without a tenant. The PDP container finds a user whom only an
attribute-based rule allows if the context has `enable_abac_authorized_users` set to `true`. The
cloud PDP never does.
""".
-spec search_subjects(permitio:client(), SubjectType :: binary(), Action, resource()) ->
    {ok, [found()]} | {error, permitio:error()}
when
    Action :: binary().
search_subjects(Client, SubjectType, Action, Resource) ->
    search_subjects(Client, SubjectType, Action, Resource, #{}).

-doc """
As `search_subjects/4`, with a context for the PDP, such as
`#{enable_abac_authorized_users => true}`. Attribute-based rules are decided without it, see
[Decisions](decisions.md#what-the-pdp-leaves-out).
""".
-spec search_subjects(permitio:client(), SubjectType, Action, resource(), Options) ->
    {ok, [found()]} | {error, permitio:error()}
when
    SubjectType :: binary(), Action :: binary(), Options :: permitio:context_options().
search_subjects(Client, SubjectType, Action, Resource, Options) ->
    search(Client, {subject, []}, Options, fun() ->
        #{
            ~"subject" => #{
                ~"type" => permitio_decisions:asked(SubjectType, ~"the subject type")
            },
            ~"action" => action(Action, ~"action"),
            ~"resource" => resource(Resource, ~"resource")
        }
    end).

-doc """
Returns the objects of a type on which a subject has a role.

This is not a decision. The PDP does not look at the action: it finds each object on which the
subject has a role, whatever the role allows, and none that only a role in the tenant allows. Ask
`evaluations/2` about the objects before you allow anything:

```erlang
{ok, Found} = permitio_authzen:search_resources(Client, Alice, ~"read", ~"document"),
{ok, Decisions} = permitio_authzen:evaluations(Client, [
    #{
        subject => Alice,
        action => ~"read",
        resource => Resource#{tenant => ~"acme", properties => #{}}
    }
 || Resource <- Found
]).
```

A result does not name the tenant of the object, and an evaluation needs it.
`permitio:get_user_permissions/2` names the tenant of each object.

The properties of a result are the stored attributes of the object. One that is called `tenant` is
left out, because an evaluation would take it for the tenant. An evaluation sends the properties,
and in the PDP container they win over the attributes that the object has by then. Set them to
`#{}` as above to decide without them.
""".
-spec search_resources(permitio:client(), subject(), Action, ResourceType) ->
    {ok, [found()]} | {error, permitio:error()}
when
    Action :: binary(), ResourceType :: binary().
search_resources(Client, Subject, Action, ResourceType) ->
    search_resources(Client, Subject, Action, ResourceType, #{}).

-doc """
As `search_resources/4`, with a context for the PDP. This is not a decision. Attribute-based rules
are decided without the context, see [Decisions](decisions.md#what-the-pdp-leaves-out).
""".
-spec search_resources(permitio:client(), subject(), Action, ResourceType, Options) ->
    {ok, [found()]} | {error, permitio:error()}
when
    Action :: binary(), ResourceType :: binary(), Options :: permitio:context_options().
search_resources(Client, Subject, Action, ResourceType, Options) ->
    search(Client, {resource, [Subject]}, Options, fun() ->
        Type = permitio_decisions:resource_type(ResourceType, ~"the resource type"),
        #{
            ~"subject" => subject(Subject, ~"subject"),
            ~"action" => action(Action, ~"action"),
            ~"resource" => #{~"type" => Type}
        }
    end).

-doc """
Returns the actions that the roles of a subject on a resource allow, each with its resource type,
such as `~"document:read"`. An evaluation takes only the part after the colon.

The PDP leaves out what a role in the tenant allows. For a whole type, the result has each action
that the subject may do on at least one object of the type. Ask `evaluation/2` about an object
before you allow anything on it.

Pass a resource without a tenant here, because the PDP container can find nothing with one.
""".
-spec search_actions(permitio:client(), subject(), resource()) ->
    {ok, [binary()]} | {error, permitio:error()}.
search_actions(Client, Subject, Resource) ->
    search_actions(Client, Subject, Resource, #{}).

-doc """
As `search_actions/3`, with a context for the PDP. Attribute-based rules are decided without it, see
[Decisions](decisions.md#what-the-pdp-leaves-out).
""".
-spec search_actions(permitio:client(), subject(), resource(), permitio:context_options()) ->
    {ok, [binary()]} | {error, permitio:error()}.
search_actions(Client, Subject, Resource, Options) ->
    search(Client, {action, [Subject]}, Options, fun() ->
        #{
            ~"subject" => subject(Subject, ~"subject"),
            ~"resource" => resource(Resource, ~"resource")
        }
    end).

%% The PDP only reads for these calls, so a POST is safe to send again.
ask(Client, Operation, Path, More) ->
    permitio_call:run(Client, More#{
        operation => Operation, method => post, path => Path, server => pdp, resend => if_failed
    }).

%% What to find, and the subject that the question names.
search(Client, {What, Subjects}, Options, Question) ->
    Name = atom_to_binary(What),
    Operation = <<"authzen_search_", Name/binary, "s">>,
    Ask = fun(View, Tokens) ->
        ask(View, Operation, <<"/access/v1/search/", Name/binary>>, #{
            body => fun(Settings) ->
                Own = permitio_decisions:own(Options),
                Page = #{~"page" => #{~"next_token" => Token} || Token <- lists:sublist(Tokens, 1)},
                Body = maps:merge(Question(), Page),
                permitio_decisions:context(Settings, Own, ~"context", Body)
            end,
            secrets => fun(_) -> permitio_decisions:hidden_keys(Subjects) end,
            reply => fun(Json, _) -> {results(What, Json), next_token(Json, Tokens)} end
        })
    end,
    maybe
        {ok, View} ?= permitio_call:with_deadline(Client, #{operation => Operation, server => pdp}),
        pages(fun(Tokens) -> Ask(View, Tokens) end, [], [])
    end.

%% The last token comes first, and the last page too.
pages(Ask, Tokens, Found) ->
    case Ask(Tokens) of
        {ok, {Items, none}} -> {ok, lists:append(lists:reverse([Items | Found]))};
        {ok, {Items, Token}} -> pages(Ask, [Token | Tokens], [Items | Found]);
        {error, Error} -> {error, Error}
    end.

%% Requests

question(Settings, Evaluation, Path) ->
    ok = permitio_decisions:fields([subject, action, resource], [context], Evaluation, Path),
    #{subject := Subject, action := Action, resource := Resource} = Evaluation,
    At = fun(Name) -> permitio_codec:at(Path, Name) end,
    permitio_decisions:context(Settings, maps:get(context, Evaluation, #{}), At(context), #{
        ~"subject" => subject(Subject, At(subject)),
        ~"action" => action(Action, At(action)),
        ~"resource" => resource(Resource, At(resource))
    }).

hidden_ids(Evaluations) ->
    permitio_decisions:hidden_keys([Subject || #{subject := Subject} <- Evaluations]).

action(Name, Path) ->
    #{~"name" => permitio_decisions:asked(Name, Path)}.

subject(Subject, Path) ->
    ok = permitio_decisions:fields([type, id], [properties], Subject, Path),
    maps:merge(
        texts([type, id], Subject, Path), permitio_decisions:free(properties, Subject, Path)
    ).

%% The PDP reads the tenant of a resource from its properties.
resource(Resource, Path) ->
    ok = permitio_decisions:fields([type], [id, tenant, properties], Resource, Path),
    Type = permitio_decisions:resource_type(map_get(type, Resource), permitio_codec:at(Path, type)),
    Given = maps:get(~"properties", permitio_decisions:free(properties, Resource, Path), #{}),
    is_map_key(~"tenant", Given) andalso
        permitio_codec:refuse(
            permitio_codec:at(Path, properties), ~"has a tenant. Use the field tenant"
        ),
    Object = (texts([id], Resource, Path))#{~"type" => Type},
    case maps:merge(Given, texts([tenant], Resource, Path)) of
        Empty when map_size(Empty) =:= 0 -> Object;
        Properties -> Object#{~"properties" => Properties}
    end.

%% Those of these fields that are there.
texts(Names, Map, Path) ->
    #{
        atom_to_binary(Name) => permitio_decisions:asked(Value, permitio_codec:at(Path, Name))
     || Name := Value <- maps:with(Names, Map)
    }.

%% Replies

read_decisions(#{~"evaluations" := Items}, Asked) when is_list(Items) ->
    ok = permitio_decisions:counted(Items, Asked, ~"questions"),
    permitio_decisions:indexed(fun read_decision/2, Items, ~"evaluations");
read_decisions(_, _) ->
    permitio_codec:unexpected(~"", ~"has no list of decisions in its field evaluations").

read_decision(Json, Path) ->
    Decision = permitio_decisions:decision(~"decision", Json, Path),
    case maps:get(~"context", Json, null) of
        null -> #{decision => Decision, context => null};
        #{} = Context -> #{decision => Decision, context => permitio_hidden:wrap(Context)};
        _ -> permitio_codec:unexpected(permitio_codec:at(Path, ~"context"), ~"is not a map")
    end.

results(What, #{~"results" := Items}) when is_list(Items) ->
    permitio_decisions:indexed(fun(Item, Path) -> result(What, Item, Path) end, Items, ~"results");
results(_, _) ->
    permitio_codec:unexpected(~"results", ~"is not a list").

result(action, #{~"name" := Name}, _) when is_binary(Name) ->
    Name;
result(action, _, Path) ->
    permitio_codec:unexpected(Path, ~"has no name");
result(What, #{~"type" := Type, ~"id" := Id} = Item, Path) when is_binary(Type), is_binary(Id) ->
    #{type => Type, id => Id, properties => properties(What, Item, Path)};
result(_, _, Path) ->
    permitio_codec:unexpected(Path, ~"has no type and id").

%% An evaluation would take an attribute of the resource with the name `tenant` for the tenant.
properties(What, Item, Path) ->
    case maps:get(~"properties", Item, null) of
        null -> permitio_hidden:wrap(#{});
        #{} = Own when What =:= resource -> permitio_hidden:wrap(maps:remove(~"tenant", Own));
        #{} = Own -> permitio_hidden:wrap(Own);
        _ -> permitio_codec:unexpected(permitio_codec:at(Path, ~"properties"), ~"is not a map")
    end.

next_token(Json, Before) ->
    Page =
        case maps:get(~"page", Json, null) of
            null -> #{};
            #{} = Map -> Map;
            _ -> permitio_codec:unexpected(~"page", ~"is not a map")
        end,
    case maps:get(~"next_token", Page, null) of
        Last when Last =:= null; Last =:= ~"" ->
            none;
        Token when is_binary(Token) ->
            %% A token that comes again would make the search endless.
            lists:member(Token, Before) andalso
                permitio_codec:unexpected(~"", ~"names a next page that it named before"),
            Token;
        _ ->
            permitio_codec:unexpected(~"page.next_token", ~"is not text")
    end.

read_metadata(#{} = Json) ->
    Names = [
        policy_decision_point,
        access_evaluation_endpoint,
        access_evaluations_endpoint,
        search_subject_endpoint,
        search_resource_endpoint,
        search_action_endpoint
    ],
    #{
        Name =>
            case Json of
                #{Text := Url} when is_binary(Url) -> Url;
                #{} -> permitio_codec:unexpected(Text, ~"is not there as text")
            end
     || Name <- Names, Text <- [atom_to_binary(Name)]
    };
read_metadata(_) ->
    permitio_codec:unexpected(~"", ~"is not a map").
