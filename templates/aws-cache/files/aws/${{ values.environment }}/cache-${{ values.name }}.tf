# ${{ values.description }}
module "cache-${{ values.name }}" {
  source      = "../../modules/cache"
  name        = "${{ values.name }}"
  prefix      = local.prefix
  environment = local.environment
  owner       = "${{ values.owner }}"

  size    = "${{ values.size }}"
  network = local.network
}
