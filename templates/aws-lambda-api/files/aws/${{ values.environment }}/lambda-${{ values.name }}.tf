# ${{ values.description }}
module "lambda-${{ values.name }}" {
  source      = "../../modules/lambda-api"
  name        = "${{ values.name }}"
  prefix      = local.prefix
  environment = local.environment
  owner       = "${{ values.owner }}"

  language   = "${{ values.language }}"
  size       = "${{ values.size }}"
  repository = "${{ values.repository }}"
  {%- if values.privateNetwork %}
  network    = local.network
  {%- endif %}
}

output "lambda-${{ values.name }}" {
  value = module.lambda-${{ values.name }}.info
}
