# What ${{ values.name }} in ${{ values.namespace }} may use
module "access-${{ values.namespace }}-${{ values.name }}" {
  source      = "../../modules/service-access"
  environment = local.environment
  owner       = "${{ values.owner }}"
  {%- if values.module %}
  role        = module.${{ values.module }}.role_name
  {%- else %}
  cluster     = local.cluster
  namespace   = "${{ values.namespace }}"
  {%- endif %}
  application = "${{ values.name }}"
  write       = ${{ "true" if values.write else "false" }}
  grants = [
    {%- for resource in values.resources %}
    module.${{ resource.spec.module }}.access,
    {%- endfor %}
  ]
}
