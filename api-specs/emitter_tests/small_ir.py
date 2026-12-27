"""Builds small IRs, and reads what the emitter makes of them."""

import re
from typing import Any

import emitter

TYPES = "src/generated/permitio_models.erl"
TABLES = "src/generated/permitio_model_specs.erl"
STRING = {"kind": "string"}
ANY = {"kind": "any"}


def field(name: str, kind: dict[str, Any] | None = None, **more: Any) -> dict[str, Any]:
    """Returns a field, which is an optional text if nothing else is said."""
    return {
        "name": name,
        "sdk_name": name,
        "doc": "",
        "type": kind or STRING,
        "required": False,
        "nullable": False,
        "default": None,
        "clears": False,
        "secret": False,
        "redacted": False,
        "only_some_calls": False,
        "constraints": {},
        "refuses": [],
    } | more


def model(name: str, direction: str, *fields: dict[str, Any], **more: Any) -> dict[str, Any]:
    """Returns an object of the API."""
    return {
        "name": name,
        "kind": "object",
        "spec": "control-plane",
        "stage": "ga",
        "internal": False,
        "direction": direction,
        "doc": "",
        "fields": list(fields),
    } | more


def enum(name: str, *values: str, **more: Any) -> dict[str, Any]:
    """Returns an enum of the API, whose values have no text if nothing else is said."""
    return {
        "name": name,
        "kind": "enum",
        "spec": "control-plane",
        "stage": "ga",
        "internal": False,
        "direction": "both",
        "doc": "",
        "values": list(values),
        "value_docs": dict.fromkeys(values, ""),
    } | more


def operation(
    service: str, method: str, required: int = 0, iterator: str | None = None, **more: Any
) -> dict[str, Any]:
    """Returns an operation with some required arguments, an optional one and no filter."""
    paging = {"iterator": {"name": iterator, "doc": None} if iterator else None}
    arguments = [{"required": True}] * required + [{"required": False}]
    return {
        "service": service,
        "method": method,
        "http_method": "GET",
        "arguments": arguments,
        "query": [{"source": "paging"}, {"source": "argument"}],
        "body": None,
        "paging": paging if iterator else None,
    } | more


def body(http_method: str, kind: dict[str, Any]) -> dict[str, Any]:
    """Returns an operation that sends a value of this type."""
    return operation("things", http_method.lower(), http_method=http_method, body={"type": kind})


def emit(*models: dict[str, Any], operations: list[dict[str, Any]] | None = None) -> dict[str, str]:
    """Returns the files for an IR with these models."""
    return emitter.emit({"format": 1, "models": list(models), "operations": operations or []})


def types(files: dict[str, str], name: str) -> list[str]:
    """Returns the fields of a type, each on one line."""
    found = re.search(rf"^-type {name}\(\) :: #{{\n(.*?)\n}}\.$", files[TYPES], re.S | re.M)
    assert found, f"There is no type {name}"
    return [" ".join(line.split()) for line in re.split(r",\n    (?=\w)", found[1])]


def rows(files: dict[str, str], name: str) -> list[str]:
    """Returns the rows of a table, each on one line."""
    found = re.search(
        rf"^model\({name}\) -> {{\w+, \[\n(.*?)\n\]}}[;.]$", files[TABLES], re.S | re.M
    )
    assert found, f"There is no table {name}"
    return [" ".join(line.split()) for line in re.split(r",\n    (?={)", found[1])]


def doc(files: dict[str, str], name: str) -> str:
    """Returns the text of a type."""
    docs = re.findall(r'^-doc """\n(.*?)\n"""\.\n-type (\w+)\(\)', files[TYPES], re.S | re.M)
    return next(text for text, owner in docs if owner == name)
