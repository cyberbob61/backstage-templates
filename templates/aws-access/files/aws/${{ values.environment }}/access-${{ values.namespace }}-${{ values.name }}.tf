# What ${{ values.name }} in ${{ values.namespace }} may use
module "access-${{ values.namespace }}-${{ values.name }}" {
  source      = "../../modules/service-access"
  environment = local.environment
  owner       = "${{ values.owner }}"
  cluster     = local.cluster
  namespace   = "${{ values.namespace }}"
  application = "${{ values.name }}"
  write       = ${{ values.write }}
  grants = [
    {%- for resource in values.resources %}
    module.${{ resource.spec.module }}.access,
    {%- endfor %}
  ]
}
