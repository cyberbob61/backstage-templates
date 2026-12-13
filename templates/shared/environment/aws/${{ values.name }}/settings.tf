# ${{ values.description }}
locals {
  environment = "${{ values.name }}"
  # Goes first in the names, S3 names must be unique across all of AWS.
  prefix = "CHANGE-ME"
}

# Nothing can be ordered here yet.
# TODO: copy the terraform and provider blocks from ../dev/settings.tf and change the key of the state.
# TODO: take the network and the clusters from ${{ values.providers | join(", ") | replace("resource:default/", "") }}.
# TODO: add "${{ values.name }}" to the environments in .github/workflows and in the forms of the templates.
{%- if values.type == "prod" %}
# TODO: the modules give copies and long backups only to the environment "prod", add this one.
{%- endif %}
{%- if values.approval %}
# TODO: add required reviewers to the GitHub environment "${{ values.name }}".
{%- endif %}
