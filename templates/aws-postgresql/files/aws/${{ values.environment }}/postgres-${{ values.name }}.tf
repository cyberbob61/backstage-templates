# ${{ values.description }}
module "postgres-${{ values.name }}" {
  source      = "../../modules/postgres"
  name        = "${{ values.name }}"
  prefix      = local.prefix
  environment = local.environment
  owner       = "${{ values.owner }}"

  size           = "${{ values.size }}"
  engine_version = "${{ values.version }}"
  network        = local.network
}
