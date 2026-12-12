# ${{ values.description }}
module "secret-${{ values.name }}" {
  source      = "../../modules/secret"
  name        = "${{ values.name }}"
  prefix      = local.prefix
  environment = local.environment
  owner       = "${{ values.owner }}"
}
