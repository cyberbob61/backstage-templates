# Backstage templates: guide for AI agents

`templates/<name>/template.yaml` is the form and the steps, `files/` next to it is what a run writes. `infrastructure/` is a starter repository that people copy and that receives the pull requests.

- The 24 templates with the names of AWS Harmonix are single files `templates/<name>.yaml`, so that they can use `./<template>/files` of the others and `./shared`. `metadata.name` is the name from Harmonix and sometimes differs from the file. What has no implementation is marked with `TODO` in the files a run writes, and the description or the README says so. Do not remove such a note before the thing works.
- The examples reuse `new-service`, `deploy-application`, `aws-ecs-service`, `aws-lambda-api`, `aws-postgresql` and `aws-access`. A new value in one of those `files` must be added to the examples too.
- A form asks only what a developer knows: name, purpose, environment, size. Encryption, backups, access and tags belong to `infrastructure/modules`.
- Every resource writes a `kind: Resource` entity into `catalog/`, and `spec.files` lists all its files including the entity. "Remove a resource" deletes exactly that list.
- Templates that start from something existing (access, secrets, changes) read its entity with `catalog:fetch`. AWS entities have `spec.module`, the name in Terraform. Applications have `spec.application`, `namespace`, `directory` and `settings`, the answers of their form.
- `templates/change-application/files/<type>` is a copy of the `files` of the template that creates this type. Change both, the tests compare them. A new question of such a form goes into `settings` too.
- Applications in ECS and Lambda have their own role, `service-access` only adds rights to it (output `role_name`). Their `spec.namespace` is `ecs-<environment>` or `lambda-<environment>` and only makes names unique.
- `aws-lambda-api` writes two folders: `service` for a new repository and `infrastructure` for the pull request. Terraform creates the function with a stub, the workflow of the service replaces the code, so the module ignores changes of it. The workflow gets the name of the function from the name of the role: keep `<function>-deploy`.
- `promote-application`, `restart-application` and `extend-preview` have no files of their own, they render the files of `change-application` and `preview-environment` with other values. A new question in those forms must be passed on there too.
- Promotion finds the application in production by name: `app-<namespace>-prod-<name>` or `ecs-prod-<name>`. Version, port and command come from development, everything else from production.
- A restart is a new mark in the manifest (`settings.restart`), so that Argo CD and Terraform do it. Never call a cluster from a template.
- `temporary-access` limits the time in the trust policy and in the rights. The nightly clean-up only deletes the files, the access must end without it.
- `scripts/locks.mjs` reads locks from the base branch, so a lock does nothing until it is merged.
- A switch that nobody touched can be missing from the values. Write `"true" if values.x else "false"` in Terraform.
- `dependsOn` and `dependencyOf` between resources are checked by `scripts/check.mjs`: both must exist and be in one environment.
- `examples/resources.yaml` is the output of the tests. When entities change, copy the new ones from `tests/out`, restart the app and run the tests again.
- Names of applications and namespaces have at most 20 characters, together they must fit into the 63 of an entity name.
- One resource is one or more files of its own. Never edit a shared file from a template, two requests would conflict.
- `environment.parameters.infraRepo` decides between the pull request and only showing the files. Keep both steps in every template.
- User text goes into YAML only through `| dump`. In Terraform it appears only in the first comment line, the form forbids line breaks and backslashes.
- Do not use `minItems` with `MultiEntityPicker`: the form adds an empty item that does not pass its own check.
- Do not use `const` in a form for a confirmation: the form fills it in by itself.
- Files with their own `${{ }}`, such as workflows, go through `copyWithoutTemplating`.
- `scripts/review.mjs` decides what is merged without a person. When a module call or a kind changes, update it and `tests/scripts.test.mjs`. It must stay an allow list.
- The auto-merge workflow runs with `pull_request_target`. It must never check out or run code from the pull request.

Check everything with `node tests/run.mjs http://localhost:7008` against a running app, and the modules with `terraform init -backend=false && terraform test` in each folder of `infrastructure/modules`.
