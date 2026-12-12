# ${{ values.description }}
module "dynamodb-${{ values.name }}" {
  source      = "../../modules/dynamodb-table"
  name        = "${{ values.name }}"
  prefix      = local.prefix
  environment = local.environment
  owner       = "${{ values.owner }}"

  key              = "${{ values.key }}"
  sort_key         = "${{ values.sortKey }}"
  expire_attribute = "${{ values.expireAttribute }}"
}
