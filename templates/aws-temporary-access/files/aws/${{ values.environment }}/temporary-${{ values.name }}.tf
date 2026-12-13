# ${{ values.reason }}
module "temporary-${{ values.name }}" {
  source      = "../../modules/temporary-access"
  name        = "${{ values.name }}"
  prefix      = local.prefix
  environment = local.environment
  owner       = "${{ values.owner }}"

  person   = "${{ values.person }}"
  last_day = "${{ values.lastDay }}"
  write    = ${{ "true" if values.write else "false" }}
  grants = [
    {%- for resource in values.resources %}
    module.${{ resource.spec.module }}.access,
    {%- endfor %}
  ]
}

output "temporary-${{ values.name }}" {
  value = module.temporary-${{ values.name }}.info
}
