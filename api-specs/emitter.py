"""Writes the types and the tables of the models in Erlang, from the IR of the spec kit."""

import html
import json
import re
import textwrap
from typing import Any

from permit_specs.references import render

DIRECTORIES = ("src/generated",)
"""The folder that holds only generated files."""

_WIDTH = 98
# erlfmt finds its mark anywhere in a comment. EDoc would warn of an unknown tag in `%% @noformat`.
_HEADER = """\
%% Written by `python3 api-specs/kit.py models`. Do not edit.
%%% % @noformat
"""
_MODULE_DOC = """\
The maps that the services take and return.

In a request, a field that is not in the map is not sent. In a reply, a field that the API left out
is `null` or its default. A type that both have, such as `t:permitio_models:mapping_rule/0`, can
mark a field with `=>`: without a value, this one is not in the map of a reply either.

A field of the type `t:permitio:hidden/1` holds a credential or personal data: call it to read it,
or open the whole reply with `permitio:reveal/1`.\
"""
_MISSING_IN_A_REPLY = "In a reply too, a field with `=>` is not in the map if it has no value."
_NEWER_IN_A_REPLY = "A reply can have a value that is newer than this list."
# The type in Erlang, and the one in the tables.
_SCALARS = {
    "string": ("binary()", "string"),
    "uuid": ("binary()", "string"),
    "date-time": ("binary()", "date_time"),
    "integer": ("integer()", "integer"),
    "number": ("number()", "number"),
    "boolean": ("boolean()", "boolean"),
    "any": ("json()", "any"),
}
_UNIONS = {"secret_texts": "permitio_proxy_configs:secret()", "texts": "[binary()]"}
# The functions whose arguments are not the client, the required ones of the IR and the options.
_ARITIES = {
    "accessRequests.all": 3,
    "accessRequests.approve": 4,
    "accessRequests.cancel": 3,
    "accessRequests.create": 3,
    "accessRequests.deny": 4,
    "accessRequests.get": 3,
    "accessRequests.list": 3,
    "accessRequests.updateReviewer": 4,
    "permit.checkUrl": 4,
    "users.getAssignedRoles": 2,
}
_MODULES = {"permit": "permitio", "authZen": "permitio_authzen"}
# The fields that are sent with their default, because the API needs a value.
_ALWAYS = {("RoleDerivationSettings", "no_direct_roles_on_object")}
# The fields that the API needs, and that are sent as null if the caller leaves them out. A null from
# the caller is refused: a lookup that found no object would give the role in the whole tenant.
_NULL_IF_LEFT_OUT = {("UserInviteCreate", "resource_instance_id")}
_DIRECTIONS = ("request", "reply", "both")
_KEYWORDS = frozenset(
    "after and andalso band begin bnot bor bsl bsr bxor case catch cond div else end fun if let "
    "maybe not of or orelse receive rem try when xor".split()
)
_CODE_OR_LINK = re.compile(r"(`[^`]*`|\[\[[^\[\]]*\]\])")
_MARKUP = re.compile(r"[\\*\[\]]|(?<!\w)_|_(?!\w)")
_LIST_MARK = re.compile(r"^(\s*\d*)(?=[-+#.)]\s)")


def emit(ir: dict[str, Any]) -> dict[str, str]:
    """Returns the text of each generated file, by its path from the root of the repository."""
    if ir["format"] != 1:
        raise ValueError(f"The emitter does not know format {ir['format']} of the IR.")
    models = [m for m in ir["models"] if m["spec"] == "control-plane" and not m["internal"]]
    for model in models:
        _check(model)
    return {
        "src/generated/permitio_models.erl": _types_module(models, _Texts(ir)),
        "src/generated/permitio_model_specs.erl": _specs_module(models),
    }


def _check(model: dict[str, Any]) -> None:
    name = model["name"]
    if model["kind"] not in ("object", "enum"):
        raise ValueError(f"The emitter does not know the kind {model['kind']} of {name}.")
    if model["direction"] not in _DIRECTIONS:
        raise ValueError(f"The emitter does not know the direction {model['direction']} of {name}.")
    for field in model.get("fields", []):
        is_known = field["refuses"] == ["blank"] and field["type"]["kind"] in ("string", "uuid")
        if field["refuses"] and (model["direction"] == "reply" or not is_known):
            raise ValueError(f"The codec has no rule for `refuses` of {name}.{field['name']}.")


class _Texts:
    """Turns the texts of the IR into Markdown, and their links into those of ExDoc."""

    def __init__(self, ir: dict[str, Any]) -> None:
        self.changed = _changed_models(ir)
        """The models that a call sends to change what is there."""
        self._arities = dict(_ARITIES)
        for operation in ir["operations"]:
            service = operation["service"]
            arity = 1 + sum(argument["required"] for argument in operation["arguments"])
            # A text about a filter needs the function that takes it.
            arity += any(parameter["source"] == "filter" for parameter in operation["query"])
            self._arities.setdefault(f"{service}.{operation['method']}", arity)
            iterator = (operation["paging"] or {}).get("iterator")
            if iterator:
                self._arities.setdefault(f"{service}.{iterator['name']}", arity)
        self._fields = {
            f"{model['name']}.{field['name']}": field["sdk_name"]
            for model in ir["models"]
            for field in model.get("fields", [])
        }

    def markdown(self, text: str) -> str:
        parts = _CODE_OR_LINK.split(text)
        # ExDoc keeps the backslash of an escaped `<`, so that one becomes an entity.
        plain = [html.escape(part, quote=False) for part in parts[::2]]
        parts[::2] = [_MARKUP.sub(r"\\\g<0>", part) for part in plain]
        return render("".join(parts), self._link)

    def _link(self, owner: str, member: str | None) -> str:
        target = f"{owner}.{member}"
        if owner[0].islower():
            module = _MODULES.get(owner, f"permitio_{_snake(owner)}")
            return f"`{module}:{_snake(member or '')}/{self._arities[target]}`"
        model = f"`t:permitio_models:{_snake(owner)}/0`"
        return model if member is None else f"`{self._fields[target]}` of {model}"


def _changed_models(ir: dict[str, Any]) -> set[str]:
    """Returns the models in the body of a PATCH or PUT, also those inside of another one."""
    models = {model["name"]: model for model in ir["models"]}
    found: set[str] = set()

    def visit(kind: dict[str, Any]) -> None:
        if kind["kind"] == "model" and kind["name"] not in found:
            found.add(kind["name"])
            for field in models[kind["name"]]["fields"]:
                visit(field["type"])
        for inner in (kind.get("items"), kind.get("values"), *kind.get("options", [])):
            if inner:
                visit(inner)

    for operation in ir["operations"]:
        if operation["body"] and operation["http_method"] in ("PATCH", "PUT"):
            visit(operation["body"]["type"])
    return found


def _snake(name: str) -> str:
    return re.sub(r"(?<!^)([A-Z])", r"_\1", name).lower()


def _atom(name: str) -> str:
    if name in _KEYWORDS or not re.fullmatch(r"[a-z][a-z0-9_]*", name):
        raise ValueError(f"{name!r} is not a plain atom.")
    return name


def _types_module(models: list[dict[str, Any]], texts: _Texts) -> str:
    names = [f"{_atom(_snake(model['name']))}/0" for model in models]
    exported = textwrap.fill(", ".join(["json/0", "json_object/0", *names]), _WIDTH - 4)
    parts = [
        _HEADER + "-module(permitio_models).",
        f'-moduledoc """\n{_MODULE_DOC}\n""".',
        "-export_type([\n" + textwrap.indent(exported, "    ") + "\n]).",
        '-doc "Any JSON value. In a request, the names in its objects can be atoms.".\n'
        "-type json() :: null | boolean() | number() | binary() | [json()] | json_object().",
        '-doc "An object with any names, such as the attributes of a user in a request.".\n'
        "-type json_object() :: #{atom() | binary() => json()}.",
    ]
    parts += [_enum(m, texts) if m["kind"] == "enum" else _object(m, texts) for m in models]
    return "\n\n".join(parts) + "\n"


def _enum(model: dict[str, Any], texts: _Texts) -> str:
    lines = [*_wrapped(texts.markdown(model["doc"])), ""]
    for value in model["values"]:
        lines += _entry(value, model["value_docs"][value], [], texts)
    lines += ["", _NEWER_IN_A_REPLY]
    return f"{_doc(lines)}\n-type {_atom(_snake(model['name']))}() :: binary()."


def _object(model: dict[str, Any], texts: _Texts) -> str:
    lines = _wrapped(texts.markdown(model["doc"]))
    can_be_missing = any(
        not field["required"] and (model["name"], field["name"]) not in _ALWAYS
        for field in model["fields"]
    )
    if model["direction"] == "both" and can_be_missing:
        lines += ["", _MISSING_IN_A_REPLY]
    if model["stage"] == "early-access":
        lines += ["", "Early access: it can change, also in a minor release."]
    lines.append("")
    for field in model["fields"]:
        lines += _field_doc(field, model, texts)
    fields = ",\n".join(f"    {_field(f, model)}" for f in model["fields"])
    return f"{_doc(lines)}\n-type {_atom(_snake(model['name']))}() :: #{{\n{fields}\n}}."


def _doc(lines: list[str]) -> str:
    return '-doc """\n' + "\n".join(lines).strip() + '\n""".'


def _wrapped(text: str, indent: str = "") -> list[str]:
    lines: list[str] = []
    for paragraph in re.split(r"\n\s*\n", text.strip()):
        if lines:
            lines.append("")
        folded = textwrap.wrap(
            " ".join(paragraph.split()),
            _WIDTH,
            initial_indent=indent,
            subsequent_indent=indent,
            break_long_words=False,
            break_on_hyphens=False,
        )
        lines += [_LIST_MARK.sub(r"\1\\", line) for line in folded]
    return lines


def _field_doc(field: dict[str, Any], model: dict[str, Any], texts: _Texts) -> list[str]:
    is_sent = model["direction"] != "reply"
    more = _notes_for_a_caller(field, model["name"], texts) if is_sent else []
    return _entry(field["sdk_name"], field["doc"], more, texts)


def _entry(name: str, doc: str, more: list[str], texts: _Texts) -> list[str]:
    """Returns an entry of a list: a name, its text of the IR if there is one, and other notes."""
    notes = [texts.markdown(doc).strip()] if doc else []
    if notes and notes[0][-1] not in ".:!?":
        notes[0] += "."
    notes += more
    lines = _wrapped(" ".join([f"`{name}`" + (":" if notes else ""), *notes]), "  ")
    return [f"- {lines[0].lstrip()}", *lines[1:]]


def _notes_for_a_caller(field: dict[str, Any], model: str, texts: _Texts) -> list[str]:
    notes = ["`null` clears it."] if field["clears"] else []
    # The text of the kit already says it for the others.
    if _is_sent_as_null(field) and (model, field["name"]) not in _NULL_IF_LEFT_OUT:
        notes.append("The SDK sends `null` if it is left out.")
    default = json.dumps(field["default"])
    if (model, field["name"]) in _ALWAYS:
        notes.append(f"The SDK sends `{default}` if it is left out.")
    # A change can keep the old value in place of the default.
    elif default != "null" and not field["required"] and model not in texts.changed:
        notes.append(f"The API uses `{default}` if it is left out.")
    return notes


def _is_sent_as_null(field: dict[str, Any]) -> bool:
    """The API needs the field, takes null, and null removes nothing there."""
    return field["required"] and field["nullable"] and not field["clears"]


def _field(field: dict[str, Any], model: dict[str, Any]) -> str:
    direction = model["direction"]
    value = _erlang_type(field["type"], direction)
    hidden = [f"permitio:hidden({value})"] if field["secret"] or field["redacted"] else []
    if direction == "reply":
        arrow, options = ":=", hidden or [value]
        null = field["nullable"] if field["required"] else field["default"] is None
    else:
        arrow = ":=" if field["required"] and not _is_sent_as_null(field) else "=>"
        options = [value, *hidden]
        takes_null = (model["name"], field["name"]) not in _NULL_IF_LEFT_OUT
        null = takes_null and (field["clears"] or _is_sent_as_null(field))
    if null:
        options.append("null")
    start = f"{_atom(field['sdk_name'])} {arrow}"
    line = f"{start} {' | '.join(options)}"
    if len(line) <= _WIDTH - 4:
        return line
    return f"{start}\n        " + "\n        | ".join(options)


def _erlang_type(kind: dict[str, Any], direction: str) -> str:
    match kind["kind"]:
        case "enum" | "model":
            return f"{_snake(kind['name'])}()"
        case "list":
            return f"[{_erlang_type(kind['items'], direction)}]"
        case "map" if direction != "reply" and kind["values"]["kind"] == "any":
            return "json_object()"
        case "map":
            key = "binary()" if direction == "reply" else "atom() | binary()"
            return f"#{{{key} => {_erlang_type(kind['values'], direction)}}}"
        case "union":
            return _UNIONS[_union(kind)]
        case _:
            return _scalar(kind)[0]


def _union(kind: dict[str, Any]) -> str:
    if kind["name"] == "ProxyConfigSecret":
        return "secret_texts"
    if [option["kind"] for option in kind["options"]] == ["string", "list"]:
        return "texts"
    raise ValueError(f"The emitter does not know the type {kind}.")


def _scalar(kind: dict[str, Any]) -> tuple[str, str]:
    if kind["kind"] not in _SCALARS:
        raise ValueError(f"The emitter does not know the type {kind}.")
    return _SCALARS[kind["kind"]]


def _specs_module(models: list[dict[str, Any]]) -> str:
    clauses = []
    for model in models:
        if model["kind"] == "object":
            rows = ",\n".join(f"    {_row(model, field)}" for field in model["fields"])
            clauses.append(
                f"model({_snake(model['name'])}) -> {{{model['direction']}, [\n{rows}\n]}}"
            )
    parts = [
        _HEADER + "-module(permitio_model_specs).\n-moduledoc false.",
        "-export([model/1]).\n-export_type([type/0, flag/0, field/0]).",
        "-type type() ::\n"
        "    string | integer | number | boolean | date_time | any | texts | secret_texts\n"
        "    | {list | map, type()} | {model, atom()}.",
        "-type flag() ::\n"
        "    required | nullable | clears | secret | redacted\n"
        "    | not_blank | {default | always, permitio_json:json()}.",
        "-type field() :: {atom(), binary(), type(), [flag()]}.",
        "-spec model(atom()) -> {request | reply | both, [field()]}.\n" + ";\n".join(clauses) + ".",
    ]
    return "\n\n".join(parts) + "\n"


def _row(model: dict[str, Any], field: dict[str, Any]) -> str:
    flags = [f for f in ("required", "nullable", "clears", "secret", "redacted") if field[f]]
    if (model["name"], field["name"]) in _NULL_IF_LEFT_OUT:
        flags = ["{always, null}"]
    if field["refuses"]:
        flags.append("not_blank")
    if (model["name"], field["name"]) in _ALWAYS:
        flags.append(f"{{always, {_term(field['default'])}}}")
    elif model["direction"] == "reply" and field["default"] is not None and not field["required"]:
        flags.append(f"{{default, {_term(field['default'])}}}")
    start = f'{{{field["sdk_name"]}, <<"{field["name"]}">>,'
    end = f"{_table_type(field['type'])}, [{', '.join(flags)}]}}"
    row = f"{start} {end}"
    return row if len(row) <= _WIDTH - 4 else f"{start}\n        {end}"


def _table_type(kind: dict[str, Any]) -> str:
    match kind["kind"]:
        case "enum":
            return "string"
        case "model":
            return f"{{model, {_snake(kind['name'])}}}"
        case "list":
            return f"{{list, {_table_type(kind['items'])}}}"
        case "map":
            return f"{{map, {_table_type(kind['values'])}}}"
        case "union":
            return _union(kind)
        case _:
            return _scalar(kind)[1]


def _term(value: Any) -> str:
    match value:
        case bool():
            return str(value).lower()
        case int():
            return str(value)
        case str() if re.fullmatch(r"[ !#-\[\]-~]*", value):
            return f'<<"{value}">>'
        case []:
            return "[]"
        case dict() if not value:
            return "#{}"
        case _:
            raise ValueError(f"The emitter does not know the default {value!r}.")
