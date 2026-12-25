%% Written by `python3 api-specs/kit.py models`. Do not edit.
%%% % @noformat
-module(permitio_model_specs).
-moduledoc false.

-export([model/1]).
-export_type([type/0, flag/0, field/0]).

-type type() ::
    string | integer | number | boolean | date_time | any | texts | secret_texts
    | {list | map, type()} | {model, atom()}.

-type flag() ::
    required | nullable | clears | secret | redacted
    | not_blank | {default | always, permitio_json:json()}.

-type field() :: {atom(), binary(), type(), [flag()]}.

-spec model(atom()) -> {request | reply | both, [field()]}.
model(access_request_create_details) -> {request, [
    {resource, <<"resource">>, string, [nullable]},
    {resource_instance, <<"resource_instance">>, string, [nullable]},
    {role, <<"role">>, string, [required]},
    {tenant, <<"tenant">>, string, [required]}
]};
model(access_request_details) -> {reply, [
    {elements_config_id, <<"element_config_id">>, string, [nullable]},
    {resource, <<"resource">>, string, [required]},
    {resource_instance, <<"resource_instance">>, string, [nullable]},
    {role, <<"role">>, string, [required]},
    {tenant, <<"tenant">>, string, [required]}
]};
model(access_request_list_item) -> {reply, [
    {details, <<"access_request_details">>, {model, access_request_details}, [required]},
    {created_at, <<"created_at">>, date_time, [required]},
    {environment_id, <<"environment_id">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {project_id, <<"project_id">>, string, [required]},
    {reason, <<"reason">>, string, [nullable]},
    {requesting_user_email, <<"requesting_user_email">>, string, [nullable, redacted]},
    {requesting_user_first_name, <<"requesting_user_first_name">>, string, [nullable, redacted]},
    {requesting_user_id, <<"requesting_user_id">>, string, [nullable]},
    {requesting_user_last_name, <<"requesting_user_last_name">>, string, [nullable, redacted]},
    {reviewed_at, <<"reviewed_at">>, date_time, [nullable]},
    {reviewer_comment, <<"reviewer_comment">>, string, [nullable]},
    {reviewer_user_id, <<"reviewer_user_id">>, string, [nullable]},
    {status, <<"status">>, string, [required]},
    {type, <<"type">>, string, [{default, <<"access_request">>}]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(access_request_read) -> {reply, [
    {details, <<"access_request_details">>, {model, access_request_details}, [required]},
    {created_at, <<"created_at">>, date_time, [required]},
    {environment_id, <<"environment_id">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {project_id, <<"project_id">>, string, [required]},
    {reason, <<"reason">>, string, [nullable]},
    {requesting_user_id, <<"requesting_user_id">>, string, [nullable]},
    {reviewed_at, <<"reviewed_at">>, date_time, [nullable]},
    {reviewer_comment, <<"reviewer_comment">>, string, [nullable]},
    {reviewer_user_id, <<"reviewer_user_id">>, string, [nullable]},
    {status, <<"status">>, string, [required]},
    {type, <<"type">>, string, [{default, <<"access_request">>}]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(access_request_review) -> {request, [
    {reviewer_comment, <<"reviewer_comment">>, string, [nullable]},
    {role, <<"role">>, string, [nullable]}
]};
model(access_request_review_deny) -> {request, [
    {reviewer_comment, <<"reviewer_comment">>, string, [nullable]}
]};
model(access_request_user_create) -> {request, [
    {details, <<"access_request_details">>, {model, access_request_create_details}, [required]},
    {reason, <<"reason">>, string, [nullable]}
]};
model(action_block_editable) -> {request, [
    {attributes, <<"attributes">>, {map, any}, [nullable, clears, redacted]},
    {description, <<"description">>, string, [nullable, clears]},
    {name, <<"name">>, string, [nullable]}
]};
model(action_block_read) -> {reply, [
    {attributes, <<"attributes">>, {map, any}, [nullable, redacted]},
    {description, <<"description">>, string, [nullable]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [nullable]},
    {name, <<"name">>, string, [nullable]}
]};
model(api_key_create) -> {request, [
    {access_level, <<"access_level">>, string, []},
    {environment_id, <<"environment_id">>, string, [nullable]},
    {name, <<"name">>, string, [nullable]},
    {object_type, <<"object_type">>, string, []},
    {organization_id, <<"organization_id">>, string, [required]},
    {owner_type, <<"owner_type">>, string, []},
    {project_id, <<"project_id">>, string, [nullable]}
]};
model(api_key_read) -> {reply, [
    {access_level, <<"access_level">>, string, [{default, <<"admin">>}]},
    {created_at, <<"created_at">>, date_time, [required]},
    {environment, <<"env">>, {model, environment_read}, [nullable]},
    {environment_id, <<"environment_id">>, string, [nullable]},
    {id, <<"id">>, string, [required]},
    {last_used_at, <<"last_used_at">>, date_time, [nullable]},
    {name, <<"name">>, string, [nullable]},
    {object_type, <<"object_type">>, string, [{default, <<"env">>}]},
    {organization_id, <<"organization_id">>, string, [required]},
    {owner_type, <<"owner_type">>, string, [required]},
    {project, <<"project">>, {model, project_read}, [nullable]},
    {project_id, <<"project_id">>, string, [nullable]},
    {secret, <<"secret">>, string, [nullable, secret]}
]};
model(attribute_block_editable) -> {request, [
    {description, <<"description">>, string, [nullable, clears]},
    {type, <<"type">>, string, [required]}
]};
model(attribute_block_read) -> {reply, [
    {description, <<"description">>, string, [nullable]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [nullable]},
    {type, <<"type">>, string, [required]}
]};
model(audit_log_action) -> {reply, [
    {created_at, <<"created_at">>, date_time, [required]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [nullable]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(audit_log_detailed_read) -> {reply, [
    {action, <<"action">>, string, [nullable]},
    {context, <<"context">>, any, [redacted]},
    {decision, <<"decision">>, boolean, [nullable]},
    {environment_id, <<"env_id">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {input, <<"input">>, any, [redacted]},
    {objects, <<"objects">>, {model, audit_log_objects}, []},
    {organization_id, <<"org_id">>, string, [required]},
    {pdp_config_id, <<"pdp_config_id">>, string, [nullable]},
    {project_id, <<"project_id">>, string, [required]},
    {query, <<"query">>, string, [nullable]},
    {raw_data, <<"raw_data">>, {map, any}, [required, redacted]},
    {resource_type, <<"resource_type">>, string, [nullable]},
    {result, <<"result">>, any, [redacted]},
    {tenant, <<"tenant">>, string, [nullable]},
    {timestamp, <<"timestamp">>, date_time, [required]},
    {user_email, <<"user_email">>, string, [nullable, redacted]},
    {user_key, <<"user_key">>, string, [nullable]},
    {user_name, <<"user_name">>, string, [nullable, redacted]}
]};
model(audit_log_objects) -> {reply, [
    {action_object, <<"action_object">>, {model, audit_log_action}, [nullable]},
    {environment_object, <<"environment_object">>, {map, any}, [nullable, redacted]},
    {organization_object, <<"organization_object">>, {map, any}, [nullable, redacted]},
    {pdp_config_object, <<"pdp_config_object">>, {map, any}, [nullable, redacted]},
    {project_object, <<"project_object">>, {map, any}, [nullable, redacted]},
    {resource_type_object, <<"resource_type_object">>, {model, audit_log_resource}, [nullable]},
    {tenant_object, <<"tenant_object">>, {model, audit_log_tenant}, [nullable]},
    {user_object, <<"user_object">>, {model, audit_log_user}, [nullable]}
]};
model(audit_log_read) -> {reply, [
    {action, <<"action">>, string, [nullable]},
    {context, <<"context">>, any, [redacted]},
    {decision, <<"decision">>, boolean, [nullable]},
    {environment_id, <<"env_id">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {input, <<"input">>, any, [redacted]},
    {organization_id, <<"org_id">>, string, [required]},
    {pdp_config_id, <<"pdp_config_id">>, string, [nullable]},
    {project_id, <<"project_id">>, string, [required]},
    {query, <<"query">>, string, [nullable]},
    {resource_type, <<"resource_type">>, string, [nullable]},
    {result, <<"result">>, any, [redacted]},
    {tenant, <<"tenant">>, string, [nullable]},
    {timestamp, <<"timestamp">>, date_time, [required]},
    {user_email, <<"user_email">>, string, [nullable, redacted]},
    {user_key, <<"user_key">>, string, [nullable]},
    {user_name, <<"user_name">>, string, [nullable, redacted]}
]};
model(audit_log_resource) -> {reply, [
    {attributes, <<"attributes">>, {list, {model, audit_log_resource_attribute}}, [nullable]},
    {created_at, <<"created_at">>, date_time, [required]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [nullable]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(audit_log_resource_attribute) -> {reply, [
    {key, <<"key">>, string, [required]},
    {type, <<"type">>, string, [required]}
]};
model(audit_log_tenant) -> {reply, [
    {attributes, <<"attributes">>, {map, any}, [nullable, redacted]},
    {created_at, <<"created_at">>, date_time, [required]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [nullable]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(audit_log_user) -> {reply, [
    {assigned_roles, <<"assigned_roles">>, {list, string}, [nullable]},
    {attributes, <<"attributes">>, {map, any}, [nullable, redacted]},
    {created_at, <<"created_at">>, date_time, [required]},
    {email, <<"email">>, string, [nullable, redacted]},
    {first_name, <<"first_name">>, string, [nullable, redacted]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {last_name, <<"last_name">>, string, [nullable, redacted]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(bulk_role_assignment_report) -> {reply, [
    {assignments_created, <<"assignments_created">>, integer, [{default, 0}]}
]};
model(bulk_role_unassignment_report) -> {reply, [
    {assignments_removed, <<"assignments_removed">>, integer, [{default, 0}]}
]};
model(condition_set_create) -> {request, [
    {conditions, <<"conditions">>, {map, any}, []},
    {description, <<"description">>, string, [nullable]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]},
    {parent_id, <<"parent_id">>, string, [nullable]},
    {resource_id, <<"resource_id">>, string, [nullable]},
    {type, <<"type">>, string, []}
]};
model(condition_set_read) -> {reply, [
    {conditions, <<"conditions">>, {map, any}, [{default, #{}}]},
    {created_at, <<"created_at">>, date_time, [required]},
    {description, <<"description">>, string, [nullable]},
    {environment_id, <<"environment_id">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {parent_id, <<"parent_id">>, string, [nullable]},
    {project_id, <<"project_id">>, string, [required]},
    {render_issue, <<"render_issue">>, {model, condition_set_render_issue_read}, [nullable]},
    {resource, <<"resource">>, {model, resource_read}, [nullable]},
    {resource_id, <<"resource_id">>, string, [nullable]},
    {type, <<"type">>, string, [{default, <<"userset">>}]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(condition_set_render_issue_read) -> {reply, [
    {code, <<"code">>, string, [required]},
    {message, <<"message">>, string, [required]},
    {since, <<"since">>, date_time, [required]}
]};
model(condition_set_rule_create) -> {request, [
    {is_resource, <<"is_resource">>, boolean, []},
    {is_role, <<"is_role">>, boolean, []},
    {permission, <<"permission">>, string, [required]},
    {resource_set, <<"resource_set">>, string, [required]},
    {user_set, <<"user_set">>, string, [required]}
]};
model(condition_set_rule_read) -> {reply, [
    {created_at, <<"created_at">>, date_time, [required]},
    {environment_id, <<"environment_id">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {permission, <<"permission">>, string, [required]},
    {project_id, <<"project_id">>, string, [required]},
    {resource_set, <<"resource_set">>, string, [required]},
    {updated_at, <<"updated_at">>, date_time, [required]},
    {user_set, <<"user_set">>, string, [required]}
]};
model(condition_set_rule_remove) -> {request, [
    {is_resource, <<"is_resource">>, boolean, []},
    {is_role, <<"is_role">>, boolean, []},
    {permission, <<"permission">>, string, [required]},
    {resource_set, <<"resource_set">>, string, [required]},
    {user_set, <<"user_set">>, string, [required]}
]};
model(condition_set_update) -> {request, [
    {conditions, <<"conditions">>, {map, any}, []},
    {description, <<"description">>, string, [nullable, clears]},
    {name, <<"name">>, string, []},
    {parent_id, <<"parent_id">>, string, [nullable, clears]}
]};
model(derived_role_block_edit) -> {request, [
    {users_with_role, <<"users_with_role">>, {list, {model, derived_role_rule_create}}, []},
    {settings, <<"when">>, {model, role_derivation_settings}, []}
]};
model(derived_role_block_read) -> {reply, [
    {id, <<"id">>, string, [required]},
    {users_with_role, <<"users_with_role">>,
        {list, {model, derived_role_rule_read}}, [{default, []}]},
    {settings, <<"when">>, {model, role_derivation_settings}, []}
]};
model(derived_role_rule_create) -> {request, [
    {linked_by_relation, <<"linked_by_relation">>, string, [required]},
    {on_resource, <<"on_resource">>, string, [required]},
    {role, <<"role">>, string, [required]},
    {settings, <<"when">>, {model, role_derivation_settings}, []}
]};
model(derived_role_rule_delete) -> {request, [
    {linked_by_relation, <<"linked_by_relation">>, string, [required]},
    {on_resource, <<"on_resource">>, string, [required]},
    {role, <<"role">>, string, [required]},
    {settings, <<"when">>, {model, role_derivation_settings}, []}
]};
model(derived_role_rule_read) -> {reply, [
    {linked_by_relation, <<"linked_by_relation">>, string, [required]},
    {on_resource, <<"on_resource">>, string, [required]},
    {relation_id, <<"relation_id">>, string, [required]},
    {resource_id, <<"resource_id">>, string, [required]},
    {role, <<"role">>, string, [required]},
    {role_id, <<"role_id">>, string, [required]},
    {settings, <<"when">>, {model, role_derivation_settings}, []}
]};
model(elements_config_create) -> {request, [
    {elements_type, <<"elements_type">>, string, [required]},
    {email_notifications, <<"email_notifications">>, boolean, []},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]},
    {roles_to_levels, <<"roles_to_levels">>, {map, {list, string}}, [required]},
    {settings, <<"settings">>, {map, any}, [required, redacted]},
    {webhook, <<"webhook">>, {model, webhook_create_with_elements}, [nullable]}
]};
model(elements_config_read) -> {reply, [
    {created_at, <<"created_at">>, date_time, [required]},
    {elements_type, <<"elements_type">>, string, [required]},
    {email_notifications, <<"email_notifications">>, boolean, [{default, false}]},
    {environment_id, <<"environment_id">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {is_active, <<"is_active">>, boolean, [required]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {project_id, <<"project_id">>, string, [required]},
    {roles_to_levels, <<"roles_to_levels">>,
        {map, {list, {model, permission_level_role_read}}}, [required]},
    {settings, <<"settings">>, {map, any}, [required, redacted]},
    {updated_at, <<"updated_at">>, date_time, [required]},
    {webhook, <<"webhook">>, {model, webhook_read}, [nullable]}
]};
model(elements_config_update) -> {request, [
    {elements_type, <<"elements_type">>, string, []},
    {email_notifications, <<"email_notifications">>, boolean, []},
    {name, <<"name">>, string, []},
    {roles_to_levels, <<"roles_to_levels">>, {map, {list, string}}, [required]},
    {settings, <<"settings">>, {map, any}, [redacted]},
    {webhook, <<"webhook">>, {model, webhook_update}, [nullable]}
]};
model(elements_login) -> {reply, [
    {elements_token, <<"element_bearer_token">>, string, [nullable, secret]},
    {error, <<"error">>, string, [nullable]},
    {error_code, <<"error_code">>, integer, [nullable]},
    {extra, <<"extra">>, string, [nullable]},
    {redirect_url, <<"redirect_url">>, string, [required, secret]},
    {token, <<"token">>, string, [nullable, secret]}
]};
model(environment_copy) -> {request, [
    {conflict_strategy, <<"conflict_strategy">>, string, []},
    {delete_target_only_condition_sets, <<"delete_target_only_condition_sets">>, boolean, []},
    {scope, <<"scope">>, {model, environment_copy_scope}, []},
    {target_environment, <<"target_env">>, {model, environment_copy_target}, [required]}
]};
model(environment_copy_scope) -> {request, [
    {custom_policies, <<"custom_policies">>, {model, environment_copy_scope_filters}, []},
    {resource_sets, <<"resource_sets">>, {model, environment_copy_scope_filters}, []},
    {resources, <<"resources">>, {model, environment_copy_scope_filters}, []},
    {roles, <<"roles">>, {model, environment_copy_scope_filters}, []},
    {user_sets, <<"user_sets">>, {model, environment_copy_scope_filters}, []}
]};
model(environment_copy_scope_filters) -> {request, [
    {exclude, <<"exclude">>, {list, string}, []},
    {include, <<"include">>, {list, string}, []}
]};
model(environment_copy_target) -> {request, [
    {existing, <<"existing">>, string, [nullable]},
    {new_environment, <<"new">>, {model, environment_create}, [nullable]}
]};
model(environment_create) -> {request, [
    {custom_branch_name, <<"custom_branch_name">>, string, [nullable]},
    {description, <<"description">>, string, [nullable]},
    {jwks, <<"jwks">>, {model, jwks_config}, [nullable]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]},
    {settings, <<"settings">>, {map, any}, [nullable, redacted]}
]};
model(environment_read) -> {reply, [
    {created_at, <<"created_at">>, date_time, [required]},
    {custom_branch_name, <<"custom_branch_name">>, string, [nullable]},
    {description, <<"description">>, string, [nullable]},
    {email_configuration, <<"email_configuration">>, string, [nullable]},
    {id, <<"id">>, string, [required]},
    {jwks, <<"jwks">>, {model, jwks_config}, [nullable]},
    {jwks_unpinned, <<"jwks_unpinned">>, {list, string}, []},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {project_id, <<"project_id">>, string, [required]},
    {settings, <<"settings">>, {map, any}, [nullable, redacted]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(environment_statistics) -> {reply, [
    {has_decision_logs, <<"has_decision_logs">>, boolean, [required]},
    {mau, <<"mau">>, integer, [required]},
    {policies, <<"policies">>, integer, [required]},
    {resources, <<"resources">>, integer, [required]},
    {roles, <<"roles">>, integer, [required]},
    {tenants, <<"tenants">>, integer, [required]},
    {users, <<"users">>, integer, [required]}
]};
model(environment_update) -> {request, [
    {custom_branch_name, <<"custom_branch_name">>, string, [nullable, clears]},
    {description, <<"description">>, string, [nullable, clears]},
    {jwks, <<"jwks">>, {model, jwks_config}, [nullable, clears]},
    {name, <<"name">>, string, []},
    {settings, <<"settings">>, {map, any}, [nullable, clears, redacted]}
]};
model(environment_with_statistics) -> {reply, [
    {created_at, <<"created_at">>, date_time, [required]},
    {custom_branch_name, <<"custom_branch_name">>, string, [nullable]},
    {description, <<"description">>, string, [nullable]},
    {id, <<"id">>, string, [required]},
    {jwks, <<"jwks">>, {model, jwks_config}, [nullable]},
    {jwks_unpinned, <<"jwks_unpinned">>, {list, string}, []},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {pdp_configs, <<"pdp_configs">>, {list, {model, pdp_config_read}}, [required]},
    {project_id, <<"project_id">>, string, [required]},
    {settings, <<"settings">>, {map, any}, [nullable, redacted]},
    {stats, <<"stats">>, {model, environment_statistics}, [required]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(error_details) -> {reply, [
    {additional_info, <<"additional_info">>, any, [redacted]},
    {error_code, <<"error_code">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {message, <<"message">>, string, [{default, <<"">>}]},
    {support_link, <<"support_link">>, string, [nullable]},
    {title, <<"title">>, string, [required]}
]};
model(group_add_role) -> {request, [
    {resource, <<"resource">>, string, [required]},
    {resource_instance, <<"resource_instance">>, string, [required, not_blank]},
    {role, <<"role">>, string, [required]},
    {tenant, <<"tenant">>, string, [required, not_blank]}
]};
model(group_assign_user) -> {request, [
    {tenant, <<"tenant">>, string, [required]}
]};
model(group_assignment) -> {request, [
    {group_instance_key, <<"group_instance_key">>, string, [required]}
]};
model(group_create) -> {request, [
    {group_instance_key, <<"group_instance_key">>, string, [required]},
    {group_resource_type_key, <<"group_resource_type_key">>, string, [nullable]},
    {group_tenant, <<"group_tenant">>, string, [required]}
]};
model(group_read) -> {reply, [
    {group_instance_key, <<"group_instance_key">>, string, [required]},
    {group_resource_type_key, <<"group_resource_type_key">>, string, [nullable]},
    {group_tenant, <<"group_tenant">>, string, [required]},
    {id, <<"id">>, string, [required]}
]};
model(group_role_read) -> {reply, [
    {key, <<"key">>, string, [required]},
    {resource, <<"resource">>, {model, group_role_resource}, [required]},
    {resource_instance, <<"resource_instance">>, {model, group_role_resource}, [required]}
]};
model(group_role_resource) -> {reply, [
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]}
]};
model(group_user_read) -> {reply, [
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]}
]};
model(group_with_members) -> {reply, [
    {assigned_roles, <<"assigned_roles">>, {list, string}, [nullable]},
    {group_instance_key, <<"group_instance_key">>, string, [required]},
    {group_resource_type_key, <<"group_resource_type_key">>, string, [nullable]},
    {group_tenant, <<"group_tenant">>, string, [required]},
    {users, <<"users">>, {list, string}, [nullable]}
]};
model(jwks) -> {both, [
    {keys, <<"keys">>, {list, {map, any}}, [required]}
]};
model(jwks_config) -> {both, [
    {audience, <<"audience">>, texts, [nullable, clears]},
    {issuer, <<"issuer">>, texts, [nullable, clears]},
    {jwks, <<"jwks">>, {model, jwks}, [nullable]},
    {ttl, <<"ttl">>, integer, [nullable, clears]},
    {url, <<"url">>, string, [nullable]},
    {user_key_claim, <<"user_key_claim">>, string, [nullable, clears]}
]};
model(mapping_rule) -> {both, [
    {action, <<"action">>, string, [nullable]},
    {headers, <<"headers">>, {map, string}, [nullable, redacted]},
    {http_method, <<"http_method">>, string, [required]},
    {priority, <<"priority">>, integer, [nullable]},
    {resource, <<"resource">>, string, [required]},
    {url, <<"url">>, string, [required]},
    {url_type, <<"url_type">>, string, [nullable]}
]};
model(mapping_rule_update) -> {request, [
    {action, <<"action">>, string, [nullable]},
    {headers, <<"headers">>, {map, string}, [nullable, redacted]},
    {http_method, <<"http_method">>, string, [required]},
    {priority, <<"priority">>, integer, [nullable]},
    {resource, <<"resource">>, string, [required]},
    {should_delete, <<"should_delete">>, boolean, []},
    {url, <<"url">>, string, [required]},
    {url_type, <<"url_type">>, string, [nullable]}
]};
model(operation_approval_create_details) -> {request, [
    {resource, <<"resource">>, string, [required]},
    {resource_instance, <<"resource_instance">>, string, [nullable]},
    {tenant, <<"tenant">>, string, [required]}
]};
model(operation_approval_details) -> {reply, [
    {elements_config_id, <<"element_config_id">>, string, [nullable]},
    {resource, <<"resource">>, string, [required]},
    {resource_instance, <<"resource_instance">>, string, [required]},
    {tenant, <<"tenant">>, string, [required]}
]};
model(operation_approval_list_item) -> {reply, [
    {details, <<"access_request_details">>, {model, operation_approval_details}, [required]},
    {created_at, <<"created_at">>, date_time, [required]},
    {environment_id, <<"environment_id">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {project_id, <<"project_id">>, string, [required]},
    {reason, <<"reason">>, string, [nullable]},
    {requesting_user_email, <<"requesting_user_email">>, string, [nullable, redacted]},
    {requesting_user_first_name, <<"requesting_user_first_name">>, string, [nullable, redacted]},
    {requesting_user_id, <<"requesting_user_id">>, string, [required]},
    {requesting_user_last_name, <<"requesting_user_last_name">>, string, [nullable, redacted]},
    {resource_instance_key, <<"resource_instance_key">>, string, [nullable]},
    {resource_key, <<"resource_key">>, string, [nullable]},
    {reviewed_at, <<"reviewed_at">>, date_time, [nullable]},
    {reviewer_comment, <<"reviewer_comment">>, string, [nullable]},
    {reviewer_user_id, <<"reviewer_user_id">>, string, [nullable]},
    {status, <<"status">>, string, [required]},
    {type, <<"type">>, string, [{default, <<"operation_approval">>}]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(operation_approval_read) -> {reply, [
    {details, <<"access_request_details">>, {model, operation_approval_details}, [required]},
    {created_at, <<"created_at">>, date_time, [required]},
    {environment_id, <<"environment_id">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {project_id, <<"project_id">>, string, [required]},
    {reason, <<"reason">>, string, [nullable]},
    {requesting_user_id, <<"requesting_user_id">>, string, [required]},
    {reviewed_at, <<"reviewed_at">>, date_time, [nullable]},
    {reviewer_comment, <<"reviewer_comment">>, string, [nullable]},
    {reviewer_user_id, <<"reviewer_user_id">>, string, [nullable]},
    {status, <<"status">>, string, [required]},
    {type, <<"type">>, string, [{default, <<"operation_approval">>}]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(operation_approval_review) -> {request, [
    {reviewer_comment, <<"reviewer_comment">>, string, [nullable]}
]};
model(operation_approval_user_create) -> {request, [
    {details, <<"access_request_details">>,
        {model, operation_approval_create_details}, [required]},
    {reason, <<"reason">>, string, [nullable]}
]};
model(pdp_config_read) -> {reply, [
    {debug_audit_logs, <<"debug_audit_logs">>, boolean, [{default, true}]},
    {environment_id, <<"environment_id">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {min_pdp_version, <<"min_pdp_version">>, string, [nullable]},
    {name, <<"name">>, string, [nullable]},
    {num_shards, <<"num_shards">>, integer, [nullable]},
    {organization_id, <<"organization_id">>, string, [required]},
    {project_id, <<"project_id">>, string, [required]}
]};
model(pdp_data_refresh_request) -> {request, [
    {reason, <<"reason">>, string, [nullable]},
    {shard_id, <<"shard_id">>, integer, [nullable]}
]};
model(pdp_data_refresh_response) -> {reply, [
    {pdp_ids, <<"pdp_ids">>, {list, string}, [required]},
    {update_id, <<"update_id">>, string, [required]}
]};
model(permission_level_role_read) -> {reply, [
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]},
    {resource_id, <<"resource_id">>, string, [required]}
]};
model(policy_guard_condition_set) -> {both, [
    {attribute, <<"attribute">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {operator, <<"operator">>, string, [required]},
    {value, <<"value">>, string, [required]}
]};
model(policy_guard_rule_create) -> {request, [
    {action_key, <<"action_key">>, string, [required]},
    {is_allowed, <<"is_allowed">>, boolean, [required]},
    {resource_key, <<"resource_key">>, string, [required]},
    {resource_set, <<"resource_set">>, {model, policy_guard_condition_set}, [nullable]},
    {role_key, <<"role_key">>, string, [nullable]},
    {user_set, <<"user_set">>, {model, policy_guard_condition_set}, [nullable]}
]};
model(policy_guard_rule_item) -> {request, [
    {action_key, <<"action_key">>, string, [required]},
    {resource_key, <<"resource_key">>, string, [required]},
    {resource_set, <<"resource_set">>, {model, policy_guard_condition_set}, [nullable]},
    {role_key, <<"role_key">>, string, [nullable]},
    {user_set, <<"user_set">>, {model, policy_guard_condition_set}, [nullable]}
]};
model(policy_guard_rule_read) -> {reply, [
    {action_key, <<"action_key">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {is_allowed, <<"is_allowed">>, boolean, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {resource_key, <<"resource_key">>, string, [required]},
    {resource_set, <<"resource_set">>, {model, policy_guard_condition_set}, [nullable]},
    {role_key, <<"role_key">>, string, [nullable]},
    {scope_id, <<"scope_id">>, string, [required]},
    {user_set, <<"user_set">>, {model, policy_guard_condition_set}, [nullable]}
]};
model(policy_guard_scope_associate) -> {request, [
    {project_id, <<"project_id">>, string, [required]}
]};
model(policy_guard_scope_create) -> {request, [
    {key, <<"key">>, string, [required]},
    {policy_guard_scope_details, <<"policy_guard_scope_details">>,
        {list, {model, policy_guard_scope_detail_create}}, [nullable]}
]};
model(policy_guard_scope_detail) -> {reply, [
    {project_id, <<"project_id">>, string, [required]}
]};
model(policy_guard_scope_detail_create) -> {request, [
    {project_id, <<"project_id">>, string, [required]}
]};
model(policy_guard_scope_read) -> {reply, [
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {policy_guard_scope_details, <<"policy_guard_scope_details">>,
        {list, {model, policy_guard_scope_detail}}, [nullable, {default, []}]}
]};
model(project_create) -> {request, [
    {active_policy_repo_id, <<"active_policy_repo_id">>, string, [nullable]},
    {description, <<"description">>, string, [nullable]},
    {initial_environments, <<"initial_environments">>, {list, {model, environment_create}}, []},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]},
    {settings, <<"settings">>, {map, any}, [nullable, redacted]},
    {urn_namespace, <<"urn_namespace">>, string, [nullable]}
]};
model(project_read) -> {reply, [
    {active_policy_repo_id, <<"active_policy_repo_id">>, string, [nullable]},
    {created_at, <<"created_at">>, date_time, [required]},
    {description, <<"description">>, string, [nullable]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {settings, <<"settings">>, {map, any}, [nullable, redacted]},
    {updated_at, <<"updated_at">>, date_time, [required]},
    {urn_namespace, <<"urn_namespace">>, string, [nullable]}
]};
model(project_update) -> {request, [
    {active_policy_repo_id, <<"active_policy_repo_id">>, string, [nullable, clears]},
    {description, <<"description">>, string, [nullable, clears]},
    {name, <<"name">>, string, []},
    {settings, <<"settings">>, {map, any}, [nullable, clears, redacted]}
]};
model(proxy_config_create) -> {request, [
    {auth_mechanism, <<"auth_mechanism">>, string, [nullable, clears]},
    {key, <<"key">>, string, [required]},
    {mapping_rules, <<"mapping_rules">>, {list, {model, mapping_rule}}, []},
    {name, <<"name">>, string, [required]},
    {secret, <<"secret">>, secret_texts, [required, nullable, clears, secret]}
]};
model(proxy_config_read) -> {reply, [
    {auth_mechanism, <<"auth_mechanism">>, string, [nullable]},
    {created_at, <<"created_at">>, date_time, [required]},
    {environment_id, <<"environment_id">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {mapping_rules, <<"mapping_rules">>, {list, {model, mapping_rule}}, [{default, []}]},
    {name, <<"name">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {project_id, <<"project_id">>, string, [required]},
    {secret, <<"secret">>, secret_texts, [required, nullable, secret]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(proxy_config_update) -> {request, [
    {auth_mechanism, <<"auth_mechanism">>, string, [nullable, clears]},
    {mapping_rules, <<"mapping_rules">>, {list, {model, mapping_rule_update}}, []},
    {name, <<"name">>, string, []},
    {secret, <<"secret">>, secret_texts, [nullable, clears, secret]}
]};
model(relation_block_read) -> {reply, [
    {resource, <<"resource">>, string, [required]},
    {resource_id, <<"resource_id">>, string, [required]}
]};
model(relation_create) -> {request, [
    {description, <<"description">>, string, [nullable]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]},
    {subject_resource, <<"subject_resource">>, string, [required]}
]};
model(relation_read) -> {reply, [
    {created_at, <<"created_at">>, date_time, [required]},
    {description, <<"description">>, string, [nullable]},
    {environment_id, <<"environment_id">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]},
    {object_resource, <<"object_resource">>, string, [required]},
    {object_resource_id, <<"object_resource_id">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {project_id, <<"project_id">>, string, [required]},
    {subject_resource, <<"subject_resource">>, string, [required]},
    {subject_resource_id, <<"subject_resource_id">>, string, [required]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(relation_summary) -> {reply, [
    {description, <<"description">>, string, [nullable]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]}
]};
model(relationship_tuple_create) -> {request, [
    {object_key, <<"object">>, string, [required]},
    {relation, <<"relation">>, string, [required]},
    {subject, <<"subject">>, string, [required]},
    {tenant, <<"tenant">>, string, [nullable]}
]};
model(relationship_tuple_delete) -> {request, [
    {object_key, <<"object">>, string, [required]},
    {relation, <<"relation">>, string, [required]},
    {subject, <<"subject">>, string, [required]}
]};
model(relationship_tuple_detailed_read) -> {reply, [
    {created_at, <<"created_at">>, date_time, [required]},
    {environment_id, <<"environment_id">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {object_key, <<"object">>, string, [required]},
    {object_details, <<"object_details">>, {model, resource_instance_summary}, [nullable]},
    {object_id, <<"object_id">>, string, [nullable]},
    {organization_id, <<"organization_id">>, string, [required]},
    {project_id, <<"project_id">>, string, [required]},
    {relation, <<"relation">>, string, [required]},
    {relation_details, <<"relation_details">>, {model, relation_summary}, [nullable]},
    {relation_id, <<"relation_id">>, string, [required]},
    {subject, <<"subject">>, string, [required]},
    {subject_details, <<"subject_details">>, {model, resource_instance_summary}, [nullable]},
    {subject_id, <<"subject_id">>, string, [required]},
    {tenant, <<"tenant">>, string, [required]},
    {tenant_details, <<"tenant_details">>, {model, tenant_summary}, [nullable]},
    {tenant_id, <<"tenant_id">>, string, [required]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(relationship_tuple_read) -> {reply, [
    {created_at, <<"created_at">>, date_time, [required]},
    {environment_id, <<"environment_id">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {object_key, <<"object">>, string, [required]},
    {object_id, <<"object_id">>, string, [nullable]},
    {organization_id, <<"organization_id">>, string, [required]},
    {project_id, <<"project_id">>, string, [required]},
    {relation, <<"relation">>, string, [required]},
    {relation_id, <<"relation_id">>, string, [required]},
    {subject, <<"subject">>, string, [required]},
    {subject_id, <<"subject_id">>, string, [required]},
    {tenant, <<"tenant">>, string, [required]},
    {tenant_id, <<"tenant_id">>, string, [required]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(relationship_tuple_summary) -> {reply, [
    {object_key, <<"object">>, string, [required]},
    {relation, <<"relation">>, string, [required]},
    {subject, <<"subject">>, string, [required]}
]};
model(resource_action_create) -> {request, [
    {attributes, <<"attributes">>, {map, any}, [nullable, redacted]},
    {description, <<"description">>, string, [nullable]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]}
]};
model(resource_action_group_create) -> {request, [
    {actions, <<"actions">>, {list, string}, []},
    {attributes, <<"attributes">>, {map, any}, [nullable, redacted]},
    {description, <<"description">>, string, [nullable]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]}
]};
model(resource_action_group_read) -> {reply, [
    {actions, <<"actions">>, {list, string}, [{default, []}]},
    {attributes, <<"attributes">>, {map, any}, [nullable, redacted]},
    {created_at, <<"created_at">>, date_time, [required]},
    {description, <<"description">>, string, [nullable]},
    {environment_id, <<"environment_id">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {project_id, <<"project_id">>, string, [required]},
    {resource_id, <<"resource_id">>, string, [required]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(resource_action_group_update) -> {request, [
    {actions, <<"actions">>, {list, string}, []},
    {attributes, <<"attributes">>, {map, any}, [nullable, clears, redacted]},
    {description, <<"description">>, string, [nullable, clears]},
    {name, <<"name">>, string, []}
]};
model(resource_action_read) -> {reply, [
    {attributes, <<"attributes">>, {map, any}, [nullable, redacted]},
    {created_at, <<"created_at">>, date_time, [required]},
    {description, <<"description">>, string, [nullable]},
    {environment_id, <<"environment_id">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {permission_name, <<"permission_name">>, string, [required]},
    {project_id, <<"project_id">>, string, [required]},
    {resource_id, <<"resource_id">>, string, [required]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(resource_action_update) -> {request, [
    {attributes, <<"attributes">>, {map, any}, [nullable, clears, redacted]},
    {description, <<"description">>, string, [nullable, clears]},
    {name, <<"name">>, string, []}
]};
model(resource_attribute_create) -> {request, [
    {description, <<"description">>, string, [nullable]},
    {key, <<"key">>, string, [required]},
    {type, <<"type">>, string, [required]}
]};
model(resource_attribute_read) -> {reply, [
    {built_in, <<"built_in">>, boolean, [required]},
    {created_at, <<"created_at">>, date_time, [required]},
    {description, <<"description">>, string, [nullable]},
    {environment_id, <<"environment_id">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {project_id, <<"project_id">>, string, [required]},
    {resource_id, <<"resource_id">>, string, [required]},
    {resource_key, <<"resource_key">>, string, [required]},
    {type, <<"type">>, string, [required]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(resource_attribute_update) -> {request, [
    {description, <<"description">>, string, [nullable, clears]},
    {type, <<"type">>, string, []}
]};
model(resource_create) -> {request, [
    {actions, <<"actions">>, {map, {model, action_block_editable}}, [required]},
    {attributes, <<"attributes">>, {map, {model, attribute_block_editable}}, [nullable]},
    {description, <<"description">>, string, [nullable]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]},
    {relations, <<"relations">>, {map, string}, [nullable]},
    {roles, <<"roles">>, {map, {model, role_block_editable}}, [nullable]},
    {type_attributes, <<"type_attributes">>, {map, any}, [nullable]},
    {urn, <<"urn">>, string, [nullable]}
]};
model(resource_instance_create) -> {request, [
    {attributes, <<"attributes">>, {map, any}, [nullable, redacted]},
    {key, <<"key">>, string, [required]},
    {resource, <<"resource">>, string, [required]},
    {tenant, <<"tenant">>, string, [required]}
]};
model(resource_instance_detailed_read) -> {reply, [
    {attributes, <<"attributes">>, {map, any}, [nullable, redacted, {default, #{}}]},
    {created_at, <<"created_at">>, date_time, [required]},
    {environment_id, <<"environment_id">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {project_id, <<"project_id">>, string, [required]},
    {relationships, <<"relationships">>, {list, {model, relationship_tuple_summary}}, [required]},
    {resource, <<"resource">>, string, [required]},
    {resource_id, <<"resource_id">>, string, [required]},
    {tenant, <<"tenant">>, string, [required]},
    {tenant_id, <<"tenant_id">>, string, [required]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(resource_instance_read) -> {reply, [
    {attributes, <<"attributes">>, {map, any}, [nullable, redacted, {default, #{}}]},
    {created_at, <<"created_at">>, date_time, [required]},
    {environment_id, <<"environment_id">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {project_id, <<"project_id">>, string, [required]},
    {resource, <<"resource">>, string, [required]},
    {resource_id, <<"resource_id">>, string, [required]},
    {tenant, <<"tenant">>, string, [required]},
    {tenant_id, <<"tenant_id">>, string, [required]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(resource_instance_summary) -> {reply, [
    {attributes, <<"attributes">>, {map, any}, [nullable, redacted, {default, #{}}]},
    {key, <<"key">>, string, [required]},
    {resource, <<"resource">>, string, [required]},
    {tenant, <<"tenant">>, string, [required]}
]};
model(resource_instance_update) -> {request, [
    {attributes, <<"attributes">>, {map, any}, [nullable, clears, redacted]}
]};
model(resource_read) -> {reply, [
    {action_groups, <<"action_groups">>, {map, {list, string}}, [{default, #{}}]},
    {actions, <<"actions">>, {map, {model, action_block_read}}, [{default, #{}}]},
    {attributes, <<"attributes">>, {map, {model, attribute_block_read}}, []},
    {created_at, <<"created_at">>, date_time, [required]},
    {description, <<"description">>, string, [nullable]},
    {environment_id, <<"environment_id">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {project_id, <<"project_id">>, string, [required]},
    {relations, <<"relations">>, {map, {model, relation_block_read}}, [{default, #{}}]},
    {roles, <<"roles">>, {map, {model, resource_role_read}}, []},
    {type_attributes, <<"type_attributes">>, {map, any}, [nullable]},
    {updated_at, <<"updated_at">>, date_time, [required]},
    {urn, <<"urn">>, string, [nullable]}
]};
model(resource_replace) -> {request, [
    {actions, <<"actions">>, {map, {model, action_block_editable}}, [required]},
    {attributes, <<"attributes">>, {map, {model, attribute_block_editable}}, [nullable]},
    {description, <<"description">>, string, [nullable, clears]},
    {name, <<"name">>, string, [required]},
    {relations, <<"relations">>, {map, string}, [nullable]},
    {roles, <<"roles">>, {map, {model, role_block_editable}}, [nullable]},
    {type_attributes, <<"type_attributes">>, {map, any}, [nullable, clears]},
    {urn, <<"urn">>, string, [nullable]}
]};
model(resource_role_create) -> {request, [
    {attributes, <<"attributes">>, {map, any}, [nullable, redacted]},
    {description, <<"description">>, string, [nullable]},
    {extended_roles, <<"extends">>, {list, string}, [nullable]},
    {granted_to, <<"granted_to">>, {model, derived_role_block_edit}, [nullable]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]},
    {permissions, <<"permissions">>, {list, string}, [nullable]}
]};
model(resource_role_read) -> {reply, [
    {attributes, <<"attributes">>, {map, any}, [nullable, redacted]},
    {created_at, <<"created_at">>, date_time, [required]},
    {description, <<"description">>, string, [nullable]},
    {environment_id, <<"environment_id">>, string, [required]},
    {extended_roles, <<"extends">>, {list, string}, [nullable, {default, []}]},
    {granted_to, <<"granted_to">>, {model, derived_role_block_read}, [nullable]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {permissions, <<"permissions">>, {list, string}, [nullable]},
    {project_id, <<"project_id">>, string, [required]},
    {resource, <<"resource">>, string, [required]},
    {resource_id, <<"resource_id">>, string, [required]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(resource_role_update) -> {request, [
    {attributes, <<"attributes">>, {map, any}, [nullable, clears, redacted]},
    {description, <<"description">>, string, [nullable, clears]},
    {extended_roles, <<"extends">>, {list, string}, [nullable]},
    {granted_to, <<"granted_to">>, {model, derived_role_block_edit}, [nullable, clears]},
    {name, <<"name">>, string, []},
    {permissions, <<"permissions">>, {list, string}, [nullable]}
]};
model(resource_update) -> {request, [
    {actions, <<"actions">>, {map, {model, action_block_editable}}, []},
    {attributes, <<"attributes">>, {map, {model, attribute_block_editable}}, [nullable]},
    {description, <<"description">>, string, [nullable, clears]},
    {name, <<"name">>, string, []},
    {relations, <<"relations">>, {map, string}, [nullable]},
    {roles, <<"roles">>, {map, {model, role_block_editable}}, [nullable]},
    {type_attributes, <<"type_attributes">>, {map, any}, [nullable, clears]},
    {urn, <<"urn">>, string, [nullable]}
]};
model(role_assignment_create) -> {request, [
    {resource_instance, <<"resource_instance">>, string, [nullable, not_blank]},
    {role, <<"role">>, string, [required]},
    {tenant, <<"tenant">>, string, [nullable, not_blank]},
    {user, <<"user">>, string, [required]}
]};
model(role_assignment_detailed_read) -> {reply, [
    {created_at, <<"created_at">>, date_time, [required]},
    {environment_id, <<"environment_id">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {project_id, <<"project_id">>, string, [required]},
    {resource_instance, <<"resource_instance">>,
        {model, role_assignment_resource_instance}, [nullable]},
    {role, <<"role">>, {model, role_assignment_role}, [required]},
    {tenant, <<"tenant">>, {model, role_assignment_tenant}, [required]},
    {user, <<"user">>, {model, role_assignment_user}, [required]}
]};
model(role_assignment_read) -> {reply, [
    {created_at, <<"created_at">>, date_time, [required]},
    {environment_id, <<"environment_id">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {project_id, <<"project_id">>, string, [required]},
    {resource_instance, <<"resource_instance">>, string, [nullable]},
    {resource_instance_id, <<"resource_instance_id">>, string, [nullable]},
    {role, <<"role">>, string, [required]},
    {role_id, <<"role_id">>, string, [required]},
    {tenant, <<"tenant">>, string, [nullable]},
    {tenant_id, <<"tenant_id">>, string, [required]},
    {user, <<"user">>, string, [required]},
    {user_id, <<"user_id">>, string, [required]}
]};
model(role_assignment_remove) -> {request, [
    {resource_instance, <<"resource_instance">>, string, [nullable, not_blank]},
    {role, <<"role">>, string, [required]},
    {tenant, <<"tenant">>, string, [required, not_blank]},
    {user, <<"user">>, string, [required]}
]};
model(role_assignment_resource_instance) -> {reply, [
    {attributes, <<"attributes">>, {map, any}, [nullable, redacted, {default, #{}}]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {resource, <<"resource">>, string, [required]}
]};
model(role_assignment_role) -> {reply, [
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]},
    {permissions, <<"permissions">>, {list, string}, [nullable]}
]};
model(role_assignment_tenant) -> {reply, [
    {attributes, <<"attributes">>, {map, any}, [nullable, redacted, {default, #{}}]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]}
]};
model(role_assignment_user) -> {reply, [
    {attributes, <<"attributes">>, {map, any}, [nullable, redacted, {default, #{}}]},
    {email, <<"email">>, string, [nullable, redacted]},
    {first_name, <<"first_name">>, string, [nullable, redacted]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {last_name, <<"last_name">>, string, [nullable, redacted]}
]};
model(role_block_editable) -> {request, [
    {attributes, <<"attributes">>, {map, any}, [nullable, clears, redacted]},
    {description, <<"description">>, string, [nullable, clears]},
    {extended_roles, <<"extends">>, {list, string}, [nullable]},
    {granted_to, <<"granted_to">>, {model, derived_role_block_edit}, [nullable, clears]},
    {name, <<"name">>, string, [required]},
    {permissions, <<"permissions">>, {list, string}, [nullable]}
]};
model(role_create) -> {request, [
    {attributes, <<"attributes">>, {map, any}, [nullable, redacted]},
    {description, <<"description">>, string, [nullable]},
    {extended_roles, <<"extends">>, {list, string}, [nullable]},
    {granted_to, <<"granted_to">>, {model, derived_role_block_edit}, [nullable]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]},
    {permissions, <<"permissions">>, {list, string}, [nullable]}
]};
model(role_create_bulk) -> {request, [
    {attributes, <<"attributes">>, {map, any}, [nullable, redacted]},
    {description, <<"description">>, string, [nullable]},
    {extended_roles, <<"extends">>, {list, string}, [nullable]},
    {granted_to, <<"granted_to">>, {model, derived_role_block_edit}, [nullable]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]},
    {permissions, <<"permissions">>, {list, string}, [nullable]},
    {resource, <<"resource">>, string, [nullable]}
]};
model(role_create_bulk_operation_result) -> {reply, [
    {created, <<"created">>, {list, string}, [required]},
    {updated, <<"updated">>, {list, string}, [required]}
]};
model(role_derivation_settings) -> {both, [
    {no_direct_roles_on_object, <<"no_direct_roles_on_object">>, boolean, [{always, false}]}
]};
model(role_read) -> {reply, [
    {attributes, <<"attributes">>, {map, any}, [nullable, redacted]},
    {created_at, <<"created_at">>, date_time, [required]},
    {description, <<"description">>, string, [nullable]},
    {environment_id, <<"environment_id">>, string, [required]},
    {extended_roles, <<"extends">>, {list, string}, [nullable]},
    {granted_to, <<"granted_to">>, {model, derived_role_block_read}, [nullable]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {permissions, <<"permissions">>, {list, string}, [nullable]},
    {project_id, <<"project_id">>, string, [required]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(role_update) -> {request, [
    {attributes, <<"attributes">>, {map, any}, [nullable, clears, redacted]},
    {description, <<"description">>, string, [nullable, clears]},
    {extended_roles, <<"extends">>, {list, string}, [nullable]},
    {granted_to, <<"granted_to">>, {model, derived_role_block_edit}, [nullable, clears]},
    {name, <<"name">>, string, []},
    {permissions, <<"permissions">>, {list, string}, [nullable]}
]};
model(task_result_environment_read) -> {reply, [
    {error, <<"error">>, {model, error_details}, [nullable]},
    {result, <<"result">>, {model, environment_read}, [nullable]},
    {status, <<"status">>, string, [required]},
    {task_id, <<"task_id">>, string, [required]}
]};
model(task_result_policy_guard_scope_read) -> {reply, [
    {error, <<"error">>, {model, error_details}, [nullable]},
    {result, <<"result">>, {model, policy_guard_scope_read}, [nullable]},
    {status, <<"status">>, string, [required]},
    {task_id, <<"task_id">>, string, [required]}
]};
model(tenant_create) -> {request, [
    {attributes, <<"attributes">>, {map, any}, [nullable, redacted]},
    {description, <<"description">>, string, [nullable]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]}
]};
model(tenant_read) -> {reply, [
    {attributes, <<"attributes">>, {map, any}, [nullable, redacted, {default, #{}}]},
    {created_at, <<"created_at">>, date_time, [required]},
    {description, <<"description">>, string, [nullable]},
    {environment_id, <<"environment_id">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {last_action_at, <<"last_action_at">>, date_time, [required]},
    {name, <<"name">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {project_id, <<"project_id">>, string, [required]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(tenant_summary) -> {reply, [
    {attributes, <<"attributes">>, {map, any}, [nullable, redacted, {default, #{}}]},
    {description, <<"description">>, string, [nullable]},
    {key, <<"key">>, string, [required]},
    {name, <<"name">>, string, [required]}
]};
model(tenant_update) -> {request, [
    {attributes, <<"attributes">>, {map, any}, [nullable, clears, redacted]},
    {description, <<"description">>, string, [nullable, clears]},
    {name, <<"name">>, string, []}
]};
model(user_create) -> {request, [
    {attributes, <<"attributes">>, {map, any}, [nullable, redacted]},
    {email, <<"email">>, string, [nullable, redacted]},
    {first_name, <<"first_name">>, string, [nullable, redacted]},
    {key, <<"key">>, string, [required]},
    {last_name, <<"last_name">>, string, [nullable, redacted]},
    {role_assignments, <<"role_assignments">>, {list, {model, user_role_create}}, [nullable]}
]};
model(user_in_tenant) -> {reply, [
    {resource_instance_roles, <<"resource_instance_roles">>,
        {list, {model, user_resource_instance_role}}, [{default, []}]},
    {roles, <<"roles">>, {list, string}, [required]},
    {status, <<"status">>, string, [required]},
    {tenant, <<"tenant">>, string, [required]}
]};
model(user_invite_approve) -> {request, [
    {attributes, <<"attributes">>, {map, any}, [required, nullable, redacted]},
    {email, <<"email">>, string, [required, redacted]},
    {key, <<"key">>, string, [required]}
]};
model(user_invite_create) -> {request, [
    {email, <<"email">>, string, [required, redacted]},
    {first_name, <<"first_name">>, string, [required, nullable, redacted]},
    {key, <<"key">>, string, [required, nullable]},
    {last_name, <<"last_name">>, string, [required, nullable, redacted]},
    {resource_instance_id, <<"resource_instance_id">>, string, [{always, null}, not_blank]},
    {role_id, <<"role_id">>, string, [required]},
    {status, <<"status">>, string, [required]},
    {tenant_id, <<"tenant_id">>, string, [required, not_blank]}
]};
model(user_invite_read) -> {reply, [
    {created_at, <<"created_at">>, date_time, [required]},
    {email, <<"email">>, string, [required, redacted]},
    {environment_id, <<"environment_id">>, string, [required]},
    {first_name, <<"first_name">>, string, [required, nullable, redacted]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required, nullable]},
    {last_name, <<"last_name">>, string, [required, nullable, redacted]},
    {organization_id, <<"organization_id">>, string, [required]},
    {project_id, <<"project_id">>, string, [required]},
    {resource_instance_id, <<"resource_instance_id">>, string, [required, nullable]},
    {role_id, <<"role_id">>, string, [required]},
    {status, <<"status">>, string, [required]},
    {tenant_id, <<"tenant_id">>, string, [required]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(user_invite_update) -> {request, [
    {email, <<"email">>, string, [required, redacted]},
    {first_name, <<"first_name">>, string, [required, nullable, clears, redacted]},
    {key, <<"key">>, string, [required, nullable, clears]},
    {last_name, <<"last_name">>, string, [required, nullable, clears, redacted]},
    {resource_instance_id, <<"resource_instance_id">>,
        string, [required, nullable, clears, not_blank]},
    {role_id, <<"role_id">>, string, [required]},
    {status, <<"status">>, string, [required]},
    {tenant_id, <<"tenant_id">>, string, [required, not_blank]}
]};
model(user_read) -> {reply, [
    {associated_tenants, <<"associated_tenants">>,
        {list, {model, user_in_tenant}}, [{default, []}]},
    {attributes, <<"attributes">>, {map, any}, [nullable, redacted, {default, #{}}]},
    {created_at, <<"created_at">>, date_time, [required]},
    {email, <<"email">>, string, [nullable, redacted]},
    {environment_id, <<"environment_id">>, string, [required]},
    {first_name, <<"first_name">>, string, [nullable, redacted]},
    {id, <<"id">>, string, [required]},
    {key, <<"key">>, string, [required]},
    {last_name, <<"last_name">>, string, [nullable, redacted]},
    {organization_id, <<"organization_id">>, string, [required]},
    {project_id, <<"project_id">>, string, [required]},
    {roles, <<"roles">>, {list, {model, user_role}}, [{default, []}]},
    {updated_at, <<"updated_at">>, date_time, [required]}
]};
model(user_resource_instance_role) -> {reply, [
    {resource, <<"resource">>, string, [required]},
    {resource_instance, <<"resource_instance">>, string, [required]},
    {role, <<"role">>, string, [required]}
]};
model(user_role) -> {reply, [
    {role, <<"role">>, string, [required]},
    {tenant, <<"tenant">>, string, [required]}
]};
model(user_role_create) -> {request, [
    {resource_instance, <<"resource_instance">>, string, [nullable, not_blank]},
    {role, <<"role">>, string, [required]},
    {tenant, <<"tenant">>, string, [nullable, not_blank]}
]};
model(user_role_remove) -> {request, [
    {resource_instance, <<"resource_instance">>, string, [nullable, not_blank]},
    {role, <<"role">>, string, [required]},
    {tenant, <<"tenant">>, string, [required, not_blank]}
]};
model(user_update) -> {request, [
    {attributes, <<"attributes">>, {map, any}, [nullable, clears, redacted]},
    {email, <<"email">>, string, [nullable, clears, redacted]},
    {first_name, <<"first_name">>, string, [nullable, clears, redacted]},
    {last_name, <<"last_name">>, string, [nullable, clears, redacted]}
]};
model(webhook_create_with_elements) -> {request, [
    {bearer_token, <<"bearer_token">>, string, [nullable, secret]},
    {url, <<"url">>, string, [required, redacted]}
]};
model(webhook_read) -> {reply, [
    {created_at, <<"created_at">>, date_time, [required]},
    {environment_id, <<"environment_id">>, string, [required]},
    {id, <<"id">>, string, [required]},
    {organization_id, <<"organization_id">>, string, [required]},
    {project_id, <<"project_id">>, string, [required]},
    {type, <<"type">>, string, [required]},
    {updated_at, <<"updated_at">>, date_time, [required]},
    {url, <<"url">>, string, [required, redacted]}
]};
model(webhook_update) -> {request, [
    {bearer_token, <<"bearer_token">>, string, [nullable, secret]},
    {url, <<"url">>, string, [required, redacted]}
]}.
