# ${{ values.description }}
module "s3-${{ values.name }}" {
  source      = "../../modules/s3-bucket"
  name        = "${{ values.name }}"
  prefix      = local.prefix
  environment = local.environment
  owner       = "${{ values.owner }}"

  versioning  = ${{ "true" if values.versioning else "false" }}
  expire_days = ${{ values.expireDays }}
}
